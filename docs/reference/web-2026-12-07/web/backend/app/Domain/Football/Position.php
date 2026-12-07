<?php

namespace App\Domain\Football;

enum Position: string
{
    case Goalkeeper = 'Goalkeeper';
    case LeftBack = 'Left back';
    case RightBack = 'Right back';
    case CentreBack = 'Centre back';
    case LeftMidfield = 'Left midfield';
    case CentreMidfield = 'Centre midfield';
    case DefensiveMidfield = 'Defensive midfield';
    case AttackingMidfield = 'Attacking midfield';
    case RightMidfield = 'Right midfield';
    case LeftWing = 'Left wing';
    case RightWing = 'Right wing';
    case CentreForward = 'Centre forward';
    case Striker = 'Striker';
}
