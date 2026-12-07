<?php

namespace App\Domain\Football\Match;

enum AttemptOutcome: string
{
    case Post = 'post';
    case Crossbar = 'crossbar';
    case Saved = 'save';
    case Blocked = 'blocked';
    case Deflected = 'deflected';
    case Goal = 'goal';
    case OwnGoal = 'own-goal';
    case Over = 'over';
    case Wide = 'wide';
}
