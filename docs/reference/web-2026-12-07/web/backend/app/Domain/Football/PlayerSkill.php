<?php

namespace App\Domain\Football;

enum PlayerSkill: string
{
    case Ace = 'Ace';
    case Supremo = 'Supremo';
    case Superb = 'Superb';
    case Excellent = 'Excellent';
    case VeryGood = 'Very good';
    case Good = 'Good';
    case NotBad = 'Not bad';
    case Bad = 'Bad';
    case Terrible = 'Terrible';
    case None = 'None';

    public static function fromRating(int $rating): self
    {
        return match (true) {
            $rating >= 230 => self::Ace, $rating >= 205 => self::Supremo,
            $rating >= 180 => self::Superb, $rating >= 155 => self::Excellent,
            $rating >= 130 => self::VeryGood, $rating >= 105 => self::Good,
            $rating >= 80 => self::NotBad, $rating >= 55 => self::Bad,
            $rating >= 25 => self::Terrible, default => self::None,
        };
    }

    public static function observedRating(int $trueRating, int $assessmentSeed, int $skillIndex, int $form = 128, int $confidence = 128): int
    {
        $mixed = (new SeededRandom((($assessmentSeed & 0xFF) << 8) | ($skillIndex & 0xFF)))->next();
        $error = (($mixed >> 8) % 25) - 12;
        $movement = intdiv($form - 128, 16) + intdiv($confidence - 128, 16);

        return max(0, min(255, $trueRating + $error + $movement));
    }
}
