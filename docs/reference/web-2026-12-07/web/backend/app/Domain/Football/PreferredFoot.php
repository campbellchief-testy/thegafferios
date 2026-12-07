<?php

namespace App\Domain\Football;

enum PreferredFoot: string
{
    case Left = 'Left';
    case Right = 'Right';
    case Both = 'Both';
}
