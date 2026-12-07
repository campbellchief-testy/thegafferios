<?php

namespace App\Domain\Football\Match;

enum PlayerActionState: int
{
    case Idle = 0;
    case PrepareKickOff = 1;
    case ExecuteKickOff = 2;
    case ExecuteOrdinaryRestart = 3;
    case UndispatchedRestartMovement = 4;
    case DevelopPossession = 5;
    case ResolveAttackingAttempt = 6;
    case PrepareCorner = 7;
    case PreparePenalty = 8;
    case PrepareGoalKick = 9;
    case PrepareFreeKick = 10;
    case ExecuteSetPiece = 11;
    case UndispatchedSetPieceMovement = 12;
    case ReceiveOrContestBall = 13;

    public function handlerAddress(): ?string
    {
        return match ($this) {
            self::PrepareKickOff => '04:54ed',
            self::ExecuteKickOff => '04:55c1',
            self::ExecuteOrdinaryRestart => '04:55fb',
            self::DevelopPossession => '04:431a',
            self::ResolveAttackingAttempt => '04:4d77',
            self::PrepareCorner => '04:5aa2',
            self::PreparePenalty => '04:5c8d',
            self::PrepareGoalKick => '04:5b86',
            self::PrepareFreeKick => '04:5da3',
            self::ExecuteSetPiece => '04:5fc5',
            self::ReceiveOrContestBall => '04:44ac',
            default => null,
        };
    }
}
