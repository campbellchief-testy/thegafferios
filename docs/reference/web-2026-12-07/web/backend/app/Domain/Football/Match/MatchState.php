<?php

namespace App\Domain\Football\Match;

final class MatchState
{
    /**
     * @param  list<LivePlayer>  $players
     * @param  array{0: int, 1: int}  $score
     */
    public function __construct(
        public array $players,
        public MatchClock $clock = new MatchClock,
        public array $score = [0, 0],
        public int $activePlayer = 0,
        public int $otherPlayer = 0,
        public int $sideSelector = 0,
        public int $pitchDirection = 0,
        public int $simulationTick = 0,
        public ?RestartType $restart = null,
    ) {
        if (count($players) !== 22) {
            throw new \InvalidArgumentException('A reconstructed match must own exactly 22 live players.');
        }
        if ($sideSelector < 0 || $sideSelector > 1 || $pitchDirection < 0 || $pitchDirection > 1) {
            throw new \InvalidArgumentException('Side selector and pitch direction must be zero or one.');
        }
    }

    /** @param array<int, callable(self, LivePlayer): void> $handlers */
    public function dispatch(array $handlers): void
    {
        if (! isset($this->players[$this->activePlayer])) {
            return;
        }

        $player = $this->players[$this->activePlayer];
        $handler = $handlers[$player->actionState()->value] ?? null;
        if ($handler !== null) {
            $handler($this, $player);
        }
    }

    public function commitGoal(int $scoringSide): void
    {
        $this->assertSide($scoringSide);
        if ($scoringSide === 0) {
            $this->score[0] = ($this->score[0] + 1) & 0xFF;

            return;
        }

        $this->score[1] = ($this->score[1] + 1) & 0xFF;
    }

    public function rollbackDisallowedGoal(int $scoringSide): void
    {
        $this->assertSide($scoringSide);
        if ($scoringSide === 0) {
            $this->score[0] = ($this->score[0] - 1) & 0xFF;

            return;
        }

        $this->score[1] = ($this->score[1] - 1) & 0xFF;
    }

    private function assertSide(int $side): void
    {
        if ($side < 0 || $side > 1) {
            throw new \InvalidArgumentException('Scoring side must be zero or one.');
        }
    }
}
