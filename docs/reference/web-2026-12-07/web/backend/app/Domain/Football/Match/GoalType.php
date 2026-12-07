<?php

namespace App\Domain\Football\Match;

enum GoalType: string
{
    case CrossFromLeft = 'cross-from-left';
    case CrossFromRight = 'cross-from-right';
    case RunAndShot = 'run-and-shot';
    case LeftWingOverlap = 'left-wing-overlap';
    case RightWingOverlap = 'right-wing-overlap';
    case CentralCombinationRun = 'central-combination-run';
    case CentralCombinationShot = 'central-combination-shot';
    case LongBall = 'long-ball';
    case DirectFreeKickLeft = 'direct-free-kick-left';
    case DirectFreeKickCentre = 'direct-free-kick-centre';
    case DirectFreeKickRight = 'direct-free-kick-right';
    case Penalty = 'penalty';
    case Interplay = 'interplay';

    public function label(): string
    {
        return match ($this) {
            self::CrossFromLeft => 'Cross from the left',
            self::CrossFromRight => 'Cross from the right',
            self::RunAndShot => 'Run and shot',
            self::LeftWingOverlap => 'Left-wing overlap',
            self::RightWingOverlap => 'Right-wing overlap',
            self::CentralCombinationRun => 'Central combination and run',
            self::CentralCombinationShot => 'Central combination and shot',
            self::LongBall => 'Long ball into the area',
            self::DirectFreeKickLeft => 'Direct free kick from the left',
            self::DirectFreeKickCentre => 'Direct free kick from the centre',
            self::DirectFreeKickRight => 'Direct free kick from the right',
            self::Penalty => 'Penalty',
            self::Interplay => 'Passing interplay',
        };
    }

    public function isDirectFreeKick(): bool
    {
        return in_array($this, [
            self::DirectFreeKickLeft,
            self::DirectFreeKickCentre,
            self::DirectFreeKickRight,
        ], true);
    }
}
