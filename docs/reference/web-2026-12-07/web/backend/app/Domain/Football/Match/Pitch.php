<?php

namespace App\Domain\Football\Match;

final class Pitch
{
    public const LENGTH_CM = 10500;

    public const WIDTH_CM = 6800;

    public static function clampX(int $x): int
    {
        return max(0, min(self::LENGTH_CM, $x));
    }

    public static function clampY(int $y): int
    {
        return max(0, min(self::WIDTH_CM, $y));
    }

    public static function percentX(int $x): int
    {
        return (int) round(self::clampX($x) * 100 / self::LENGTH_CM);
    }

    public static function percentY(int $y): int
    {
        return (int) round(self::clampY($y) * 100 / self::WIDTH_CM);
    }

    public static function distance(int $fromX, int $fromY, int $toX, int $toY): int
    {
        return (int) round(sqrt(($toX - $fromX) ** 2 + ($toY - $fromY) ** 2));
    }
}
