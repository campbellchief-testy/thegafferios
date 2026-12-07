<?php

namespace App\Application\Careers;

use App\Infrastructure\Persistence\SaveMigratorRegistry;
use App\Infrastructure\Persistence\SnapshotCodec;
use App\Models\Career;
use App\Models\CareerHead;
use App\Models\CareerSnapshot;
use Illuminate\Support\Facades\DB;

final class SnapshotService
{
    public function __construct(
        private readonly SnapshotCodec $codec,
        private readonly SaveMigratorRegistry $migrators,
    ) {}

    /** @param array<string, mixed> $state */
    public function commit(Career $career, array $state, string $kind, int $expectedVersion, ?string $idempotencyKey = null): CareerSnapshot
    {
        return DB::transaction(function () use ($career, $state, $kind, $expectedVersion, $idempotencyKey): CareerSnapshot {
            $head = CareerHead::query()->whereKey($career->getKey())->lockForUpdate()->firstOrFail();
            if ((int) $head->optimistic_version !== $expectedVersion) {
                throw new \DomainException('The career was changed in another session. Reload before saving.');
            }
            if ($idempotencyKey !== null) {
                $existing = CareerSnapshot::query()->whereBelongsTo($career)->where('idempotency_key', $idempotencyKey)->first();
                if ($existing !== null) {
                    return $existing;
                }
            }

            $schemaVersion = $this->migrators->currentVersion();
            $envelope = ['schema_version' => $schemaVersion, 'game_data_version' => $career->game_data_version ?? 'bootstrap-v1', 'state' => $state];
            $encoded = $this->codec->encode($envelope);
            $snapshot = new CareerSnapshot;
            $snapshot->forceFill(array_merge($encoded, [
                'career_id' => $career->getKey(), 'kind' => $kind,
                'generation' => $expectedVersion + 1, 'schema_version' => $schemaVersion,
                'idempotency_key' => $idempotencyKey,
            ]))->save();

            $head->forceFill([
                'previous_snapshot_id' => $head->current_snapshot_id,
                'current_snapshot_id' => $snapshot->getKey(),
                'optimistic_version' => $expectedVersion + 1,
                'recovery_status' => 'healthy',
            ])->save();
            $career->forceFill([
                'optimistic_version' => $expectedVersion + 1,
                'save_schema_version' => $schemaVersion,
                'last_played_at' => now(),
            ])->save();

            return $snapshot;
        }, 3);
    }

    /** @return array<string, mixed> */
    public function load(Career $career): array
    {
        return DB::transaction(function () use ($career): array {
            $head = CareerHead::query()->whereKey($career->getKey())->lockForUpdate()->firstOrFail();
            $current = CareerSnapshot::query()->find($head->current_snapshot_id);
            try {
                return $this->validatedState($current);
            } catch (\UnexpectedValueException) {
                $previous = CareerSnapshot::query()->find($head->previous_snapshot_id);
                $state = $this->validatedState($previous);
                $head->forceFill([
                    'current_snapshot_id' => $previous?->getKey(),
                    'previous_snapshot_id' => null,
                    'recovery_status' => 'recovered_previous_generation',
                ])->save();

                return $state;
            }
        }, 3);
    }

    /** @return array<string, mixed> */
    private function validatedState(?CareerSnapshot $snapshot): array
    {
        if ($snapshot === null) {
            throw new \UnexpectedValueException('No valid career snapshot is available.');
        }
        $decoded = $this->codec->decode(
            (string) $snapshot->payload,
            (string) $snapshot->checksum,
            (int) $snapshot->uncompressed_length,
            (string) $snapshot->compression,
        );
        if (($decoded['schema_version'] ?? null) !== (int) $snapshot->schema_version || ! is_array($decoded['state'] ?? null)) {
            throw new \UnexpectedValueException('Snapshot schema header is invalid.');
        }

        return $this->migrators->migrate($decoded['state'], (int) $snapshot->schema_version);
    }
}
