<?php

namespace App\Application\Careers;

use App\Application\Credits\CreditService;
use App\Domain\Football\WorldFactory;
use App\Models\Career;
use App\Models\CareerHead;
use App\Models\CareerManualSlot;
use App\Models\CareerSnapshot;
use App\Models\CreditWallet;
use App\Models\User;
use Illuminate\Support\Facades\DB;

final class CareerService
{
    public function __construct(
        private readonly SnapshotService $snapshots,
        private readonly CreditService $credits,
        private readonly WorldFactory $worlds,
    ) {}

    public function create(User $user, string $name, string $clubName, string $country = 'England'): Career
    {
        return DB::transaction(function () use ($user, $name, $clubName, $country): Career {
            $career = new Career;
            $career->forceFill(['user_id' => $user->getKey(), 'name' => $name, 'club_name' => $clubName])->save();
            $seed = (0x4741 + (int) $career->getKey() * 313 + (int) $user->getKey() * 97) & 0xFFFF;
            $career->forceFill(['game_data_version' => 'next-world-v1', 'base_seed' => $seed])->save();
            $head = new CareerHead;
            $head->forceFill(['career_id' => $career->getKey()])->save();
            $this->snapshots->commit($career, $this->emptyState($career, $country), 'autosave', 0, 'career-created');

            return $career->refresh();
        }, 3);
    }

    public function manualSave(User $user, Career $career, string $slotName, string $idempotencyKey, int $expectedVersion): CareerSnapshot
    {
        return DB::transaction(function () use ($user, $career, $slotName, $idempotencyKey, $expectedVersion): CareerSnapshot {
            $existing = CareerSnapshot::query()->whereBelongsTo($career)->where('idempotency_key', $idempotencyKey)->first();
            if ($existing !== null) {
                $matchesOriginalOperation = CareerManualSlot::query()
                    ->where('user_id', $user->getKey())
                    ->where('name', $slotName)
                    ->where('snapshot_id', $existing->getKey())
                    ->exists();
                if (! $matchesOriginalOperation) {
                    throw new \DomainException('The idempotency key was already used for a different save operation.');
                }

                return $existing;
            }
            $state = $this->snapshots->load($career);
            $slot = CareerManualSlot::query()->where('user_id', $user->getKey())->where('name', $slotName)->lockForUpdate()->first();
            if ($slot === null && CareerManualSlot::query()->where('user_id', $user->getKey())->count() >= 5) {
                throw new \DomainException('No more than five named manual save slots are allowed.');
            }
            $snapshot = $this->snapshots->commit($career->refresh(), $state, 'manual', $expectedVersion, $idempotencyKey);
            CareerManualSlot::query()->updateOrInsert(
                ['user_id' => $user->getKey(), 'name' => $slotName],
                ['career_id' => $career->getKey(), 'snapshot_id' => $snapshot->getKey(), 'created_at' => $slot === null ? now() : $slot->created_at, 'updated_at' => now()],
            );

            return $snapshot;
        }, 3);
    }

    /** @return array{balance: int, unlimited: bool} */
    public function consumeLoad(User $user, Career $career, string $idempotencyKey): array
    {
        return DB::transaction(function () use ($user, $career, $idempotencyKey): array {
            $reference = 'career-load:'.$career->getKey().':'.$idempotencyKey;
            $this->credits->consumeCareerLoad($user, $reference);
            $wallet = CreditWallet::query()->where('user_id', $user->getKey())->firstOrFail();

            return ['balance' => (int) $wallet->balance, 'unlimited' => (bool) $wallet->unlimited];
        }, 3);
    }

    /** @return array<string, mixed> */
    private function emptyState(Career $career, string $country): array
    {
        return [
            'career' => ['name' => $career->name, 'country' => $country, 'season' => 1, 'game_week' => 1],
            'club' => ['name' => $career->club_name, 'country' => $country, 'reputation' => 'Local'],
            'rng' => ['seed' => $career->base_seed],
            'football' => $this->worlds->create((int) $career->base_seed, $career->club_name, $country),
        ];
    }
}
