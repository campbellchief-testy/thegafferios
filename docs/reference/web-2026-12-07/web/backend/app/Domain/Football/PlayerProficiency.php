<?php

namespace App\Domain\Football;

enum PlayerProficiency: string
{
    case Natural = 'Natural';
    case Accomplished = 'Accomplished';
    case Competent = 'Competent';
    case Emergency = 'Emergency';
}
