<?php

namespace App\Domain\Football\Match;

final class RestartResolver
{
    public function prepare(
        MatchState $state,
        RestartType $restart,
        int $side,
        int $takerIndex,
        int $deadBallDelay = 1,
    ): MatchEvent {
        if ($side < 0 || $side > 1 || ! isset($state->players[$takerIndex])) {
            throw new \InvalidArgumentException('Restart side or taker is invalid.');
        }

        $state->sideSelector = $side;
        $state->activePlayer = $takerIndex;
        $state->restart = $restart;
        $state->clock->delay = max(0, $deadBallDelay);
        $state->players[$takerIndex]->setActionState($restart->preparationState());

        return new MatchEvent(
            id: sprintf('E%06d', $state->simulationTick),
            commentaryId: $restart->preparationCommentaryId(),
            simulationTick: $state->simulationTick,
            side: $side,
            primaryPlayerId: $state->players[$takerIndex]->persistentPlayerId(),
            metadata: ['restart' => $restart->value],
        );
    }
}
