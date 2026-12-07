<?php

namespace App\Domain\Football;

final class ChairmanProfile
{
    private const FIRST_NAMES = [
        'Arthur', 'Bernard', 'Charles', 'Douglas', 'Edward', 'Francis',
        'George', 'Harold', 'Ian', 'James', 'Kenneth', 'Leonard',
        'Michael', 'Nicholas', 'Peter', 'Richard', 'Stanley', 'Thomas',
        'Victor', 'William',
    ];

    private const LAST_NAMES = [
        'Ashcroft', 'Bannister', 'Cartwright', 'Davenport', 'Ellwood',
        'Fairchild', 'Grantham', 'Hargreaves', 'Ingleby', 'Kershaw',
        'Langford', 'Mortimer', 'Northwood', 'Pemberton', 'Redmayne',
        'Sinclair', 'Thornley', 'Underwood', 'Whitmore', 'Yardley',
    ];

    /**
     * @return array{
     *     chairman_name: string, wealth: string, attitude: string,
     *     patience: int, ambition: int, prudence: int, youth_focus: int
     * }
     */
    public static function forClub(
        string $sourceName,
        string $reputation = ClubReputation::National->value,
        ?int $clubKey = null,
    ): array {
        $profile = match ($sourceName) {
            'Manchester Utd' => [
                'attitude' => 'Impatient', 'patience' => 24, 'ambition' => 94,
                'prudence' => 52, 'youth_focus' => 62,
            ],
            'Chelsea' => [
                'attitude' => 'Impatient', 'patience' => 20, 'ambition' => 96,
                'prudence' => 42, 'youth_focus' => 54,
            ],
            'Tottenham H' => [
                'attitude' => 'Impatient', 'patience' => 28, 'ambition' => 86,
                'prudence' => 70, 'youth_focus' => 58,
            ],
            'Arsenal' => [
                'attitude' => 'Patient', 'patience' => 82, 'ambition' => 88,
                'prudence' => 72, 'youth_focus' => 94,
            ],
            'Manchester City' => [
                'attitude' => 'Patient', 'patience' => 78, 'ambition' => 98,
                'prudence' => 46, 'youth_focus' => 72,
            ],
            'Everton' => [
                'attitude' => 'Patient', 'patience' => 80, 'ambition' => 72,
                'prudence' => 78, 'youth_focus' => 92,
            ],
            'Rangers' => [
                'attitude' => 'Patient', 'patience' => 76, 'ambition' => 90,
                'prudence' => 68, 'youth_focus' => 74,
            ],
            'Celtic' => [
                'attitude' => 'Impatient', 'patience' => 26, 'ambition' => 92,
                'prudence' => 62, 'youth_focus' => 78,
            ],
            'Real Madrid', 'Barcelona' => [
                'attitude' => 'Impatient', 'patience' => 18, 'ambition' => 100,
                'prudence' => 38, 'youth_focus' => 70,
            ],
            default => self::generated($sourceName),
        };

        $identityIndex = $clubKey ?? (int) sprintf('%u', crc32($sourceName));

        return [
            'chairman_name' => self::nameForIndex($identityIndex),
            'wealth' => self::wealthFor($reputation, $profile),
            ...$profile,
        ];
    }

    /** @return array{attitude: string, patience: int, ambition: int, prudence: int, youth_focus: int} */
    private static function generated(string $sourceName): array
    {
        $seed = (int) sprintf('%u', crc32($sourceName));
        $patience = 25 + ($seed % 61);

        return [
            'attitude' => match (true) {
                $patience <= 39 => 'Impatient',
                $patience >= 70 => 'Patient',
                default => 'Balanced',
            },
            'patience' => $patience,
            'ambition' => 45 + (intdiv($seed, 7) % 51),
            'prudence' => 35 + (intdiv($seed, 13) % 56),
            'youth_focus' => 25 + (intdiv($seed, 19) % 71),
        ];
    }

    private static function nameForIndex(int $index): string
    {
        $index = abs($index);

        return self::FIRST_NAMES[$index % count(self::FIRST_NAMES)]
            .' '
            .self::LAST_NAMES[intdiv($index, count(self::FIRST_NAMES)) % count(self::LAST_NAMES)];
    }

    /** @param array{ambition: int, prudence: int} $profile */
    private static function wealthFor(string $reputation, array $profile): string
    {
        $reputationScore = match (ClubReputation::tryFrom($reputation)) {
            ClubReputation::World => 90,
            ClubReputation::Continental => 78,
            ClubReputation::National => 65,
            ClubReputation::Regional => 52,
            ClubReputation::Local => 40,
            ClubReputation::Obscure => 28,
            ClubReputation::Minnow => 15,
            default => 50,
        };
        $variation = ((int) sprintf('%u', crc32($reputation.'|'.$profile['ambition'].'|'.$profile['prudence'])) % 13) - 6;
        $score = $reputationScore
            + intdiv($profile['ambition'] - 50, 5)
            - intdiv($profile['prudence'] - 50, 10)
            + $variation;

        return match (true) {
            $score >= 88 => 'Mega rich',
            $score >= 70 => 'Rich',
            $score >= 50 => 'Comfortable',
            $score >= 30 => 'Modest',
            default => 'Miserly',
        };
    }
}
