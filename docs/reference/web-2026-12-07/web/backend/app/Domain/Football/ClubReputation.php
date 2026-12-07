<?php

namespace App\Domain\Football;

enum ClubReputation: string
{
    case World = 'World';
    case Continental = 'Continental';
    case National = 'National';
    case Regional = 'Regional';
    case Local = 'Local';
    case Obscure = 'Obscure';
    case Minnow = 'Minnow';

    /**
     * Return the reputation a club starts a new career with.
     *
     * Source names are deliberately used here so a user-renamed club retains
     * the reputation of the club it replaced.
     */
    public static function initial(string $sourceName, string $division, int $divisionRank, int $strength): self
    {
        if (in_array($sourceName, [
            'Liverpool', 'Manchester Utd', 'Arsenal', 'Chelsea',
            'Rangers', 'Celtic', 'Real Madrid', 'Barcelona', 'Paris St Germain',
        ], true)) {
            return self::World;
        }

        if (in_array($sourceName, ['Tottenham H', 'Manchester City', 'Aston Villa'], true)) {
            return self::Continental;
        }

        return match ($division) {
            'Premier League' => self::National,
            'Championship' => match (true) {
                $divisionRank <= 6 => self::National,
                $divisionRank <= 12 => self::Regional,
                default => self::Local,
            },
            'League One' => match (true) {
                $divisionRank <= 4 => self::Regional,
                $divisionRank <= 12 => self::Local,
                default => self::Obscure,
            },
            'League Two' => match (true) {
                $divisionRank <= 4 => self::Local,
                $divisionRank <= 12 => self::Obscure,
                default => self::Minnow,
            },
            'Euro Super League' => match (true) {
                $divisionRank <= 4 => self::World,
                $divisionRank <= 12 => self::Continental,
                default => self::National,
            },
            'English non-league' => $divisionRank <= 8 ? self::Obscure : self::Minnow,
            default => self::fromRating($strength + 8),
        };
    }

    public static function fromRating(int $rating): self
    {
        return match (true) {
            $rating >= 220 => self::World, $rating >= 190 => self::Continental,
            $rating >= 160 => self::National, $rating >= 125 => self::Regional,
            $rating >= 90 => self::Local, $rating >= 55 => self::Obscure,
            default => self::Minnow,
        };
    }
}
