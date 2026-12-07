<?php

namespace App\Domain\Football\Match;

enum RestartType: string
{
    case KickOff = 'kick-off';
    case ThrowIn = 'throw-in';
    case Corner = 'corner';
    case Penalty = 'penalty';
    case GoalKick = 'goal-kick';
    case FreeKick = 'free-kick';

    public function preparationState(): PlayerActionState
    {
        return match ($this) {
            self::KickOff => PlayerActionState::PrepareKickOff,
            self::ThrowIn => PlayerActionState::ExecuteOrdinaryRestart,
            self::Corner => PlayerActionState::PrepareCorner,
            self::Penalty => PlayerActionState::PreparePenalty,
            self::GoalKick => PlayerActionState::PrepareGoalKick,
            self::FreeKick => PlayerActionState::PrepareFreeKick,
        };
    }

    public function preparationCommentaryId(): int
    {
        return match ($this) {
            self::KickOff => 49,
            self::ThrowIn => 42,
            self::Corner => 44,
            self::Penalty => 47,
            self::GoalKick => 46,
            self::FreeKick => 48,
        };
    }
}
