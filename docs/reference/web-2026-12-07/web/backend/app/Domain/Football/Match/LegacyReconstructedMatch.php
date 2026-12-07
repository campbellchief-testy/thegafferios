<?php

namespace App\Domain\Football\Match;

use App\Domain\Football\SeededRandom;

final class LegacyReconstructedMatch
{
    public function __construct(private readonly RestartResolver $restarts) {}

    /** @param list<int> $persistentPlayerIds */
    public function initialise(array $persistentPlayerIds, int $seed): MatchState
    {
        if (count($persistentPlayerIds) !== 22 || count(array_unique($persistentPlayerIds)) !== 22) {
            throw new \InvalidArgumentException('Match initialisation requires 22 unique persistent player IDs.');
        }

        $rng = new SeededRandom($seed);
        $players = array_map(
            fn (int $playerId, int $slot): LivePlayer => LivePlayer::initialise($playerId, $slot),
            $persistentPlayerIds,
            array_keys($persistentPlayerIds),
        );

        return new MatchState(players: $players, sideSelector: $rng->between(0, 1));
    }

    /**
     * @param  array<int, callable(MatchState, LivePlayer): void>  $handlers
     * @return list<MatchEvent>
     */
    public function step(MatchState $state, array $handlers = []): array
    {
        if ($state->clock->atBoundary) {
            return [];
        }

        $state->simulationTick++;
        $state->dispatch($handlers);
        $state->clock->advance();

        return [];
    }

    /** @return list<MatchEvent> */
    public function prepareRestart(
        MatchState $state,
        RestartType $restart,
        int $side,
        int $takerIndex,
        int $deadBallDelay = 1,
    ): array {
        return [$this->restarts->prepare($state, $restart, $side, $takerIndex, $deadBallDelay)];
    }

    /**
     * @param  array<int, callable(MatchState, LivePlayer): void>  $handlers
     * @return list<MatchEvent>
     */
    public function runPhase(MatchState $state, array $handlers = []): array
    {
        $events = [];
        while (! $state->clock->atBoundary) {
            array_push($events, ...$this->step($state, $handlers));
        }

        return $events;
    }
}
