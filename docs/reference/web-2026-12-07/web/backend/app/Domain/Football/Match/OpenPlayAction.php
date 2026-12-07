<?php

namespace App\Domain\Football\Match;

enum OpenPlayAction: string
{
    case ShortPass = 'short-pass';
    case LongPass = 'long-pass';
    case HighBall = 'high-ball';
    case Cross = 'cross';
    case Run = 'run';
    case Clearance = 'clearance';
    case Attempt = 'attempt';
}
