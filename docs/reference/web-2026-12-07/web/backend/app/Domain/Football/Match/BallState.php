<?php

namespace App\Domain\Football\Match;

final class BallState
{
    private function __construct(
        public string $kind,
        public int $x,
        public int $y,
        public int $z,
        public ?int $ownerKey,
        public int $startX,
        public int $startY,
        public int $targetX,
        public int $targetY,
        public int $startedTick,
        public int $arrivalTick,
        public ?int $intendedReceiverKey,
        public string $action,
        public int $trajectoryHeight,
    ) {}

    public static function controlled(int $ownerKey, int $x, int $y, int $tick): self
    {
        return new self('controlled', $x, $y, 0, $ownerKey, $x, $y, $x, $y, $tick, $tick, null, 'control', 0);
    }

    public static function dead(int $x, int $y, int $tick, string $restart): self
    {
        return new self('dead', $x, $y, 0, null, $x, $y, $x, $y, $tick, $tick, null, $restart, 0);
    }

    public function launch(string $action, int $sourceKey, ?int $receiverKey, int $targetX, int $targetY, int $tick, int $duration, int $height): void
    {
        $this->kind = 'in-flight';
        $this->ownerKey = null;
        $this->startX = $this->x;
        $this->startY = $this->y;
        $this->targetX = Pitch::clampX($targetX);
        $this->targetY = Pitch::clampY($targetY);
        $this->startedTick = $tick;
        $this->arrivalTick = $tick + max(1, $duration);
        $this->intendedReceiverKey = $receiverKey;
        $this->action = $action;
        $this->trajectoryHeight = max(0, $height);
        $this->z = 0;
    }

    public function advance(int $tick): bool
    {
        if ($this->kind !== 'in-flight') {
            return false;
        }
        $duration = max(1, $this->arrivalTick - $this->startedTick);
        $progress = min($duration, max(0, $tick - $this->startedTick));
        $this->x = Pitch::clampX($this->startX + intdiv(($this->targetX - $this->startX) * $progress, $duration));
        $this->y = Pitch::clampY($this->startY + intdiv(($this->targetY - $this->startY) * $progress, $duration));
        $this->z = $this->trajectoryHeight === 0 ? 0 : max(0, intdiv(4 * $this->trajectoryHeight * $progress * ($duration - $progress), $duration * $duration));

        return $tick >= $this->arrivalTick;
    }

    public function control(int $ownerKey, int $x, int $y, int $tick): void
    {
        $this->kind = 'controlled';
        $this->ownerKey = $ownerKey;
        $this->x = Pitch::clampX($x);
        $this->y = Pitch::clampY($y);
        $this->z = 0;
        $this->startedTick = $tick;
        $this->arrivalTick = $tick;
        $this->intendedReceiverKey = null;
        $this->action = 'control';
        $this->trajectoryHeight = 0;
    }
}
