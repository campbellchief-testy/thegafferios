<?php

namespace App\Domain\Football;

final class PlayerFitness
{
    public static function label(int $rating): string
    {
        return match (true) {
            $rating >= 220 => 'Excellent', $rating >= 185 => 'Very good',
            $rating >= 150 => 'Good', $rating >= 115 => 'Not bad',
            $rating >= 80 => 'Bad', default => 'Terrible',
        };
    }
}
