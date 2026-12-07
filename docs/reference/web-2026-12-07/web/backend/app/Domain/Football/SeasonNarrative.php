<?php

namespace App\Domain\Football;

final class SeasonNarrative
{
    private const DEEP_RIVALRIES = [
        ['Liverpool', 'Manchester Utd'],
        ['Manchester Utd', 'Arsenal'],
        ['Arsenal', 'Chelsea'],
        ['Rangers', 'Celtic'],
    ];

    /**
     * @param  array<string, mixed>  $world
     * @return array<string, mixed>
     */
    public function initialize(array $world, int $clubKey): array
    {
        $club = $world['clubs'][$clubKey];
        $profile = $club['chairman_profile'] ?? ChairmanProfile::forClub((string) ($club['source_name'] ?? $club['name']));
        $targetRank = $this->expectedRank($world, $clubKey);
        $reputation = (string) ($club['reputation'] ?? 'Local');
        $cupLabel = match ($reputation) {
            'World' => 'Challenge for major cup honours',
            'Continental' => 'Reach the latter stages of a cup',
            'National' => 'Make a serious cup run',
            default => 'Give the supporters a cup run',
        };
        $expectations = [
            $this->leagueExpectation($world, $clubKey, $targetRank),
            $this->expectation('cups', $cupLabel, 'Cup performances will form part of the end-of-season review.'),
        ];
        $youthFocus = (int) ($profile['youth_focus'] ?? 50);
        if ($youthFocus >= 70) {
            $expectations[] = $this->expectation(
                'youth',
                'Develop the next generation',
                $youthFocus >= 90
                    ? 'The chairman expects academy players to earn meaningful first-team opportunities.'
                    : 'Young players should have a visible route into the senior side.',
            );
        }
        $tactics = TeamTactics::normalize(is_array($club['default_tactics'] ?? null) ? $club['default_tactics'] : []);
        $mentality = TeamTactics::mentality($tactics);
        $expectations[] = $this->expectation(
            'identity',
            match ($mentality) {
                'all-out' => 'Play fearless attacking football',
                'attacking' => 'Take the game to the opposition',
                'cautious' => 'Build a disciplined, difficult-to-beat side',
                default => 'Play purposeful, balanced football',
            },
            match ($mentality) {
                'all-out' => 'The crowd expects ambition, goals and front-foot football.',
                'attacking' => 'The board wants positive football without losing control of matches.',
                'cautious' => 'Organisation, resilience and defensive standards matter at this club.',
                default => 'The team should combine control with enough ambition to excite the crowd.',
            },
        );
        if ((int) ($profile['prudence'] ?? 50) >= 65) {
            $expectations[] = $this->expectation(
                'finance',
                'Keep wages under control',
                'Remain within the weekly wage budget while keeping the squad competitive.',
                $this->financialStatus($world),
            );
        }
        $rival = $this->deepRival((string) ($club['source_name'] ?? $club['name']));
        if ($rival !== null) {
            $expectations[] = $this->expectation(
                'rivalry',
                "Deliver against {$rival}",
                'The chairman and supporters place special importance on the season’s rivalry fixtures.',
            );
        }

        return [
            'season' => (int) $world['calendar']['season'],
            'club_key' => $clubKey,
            'club_name' => (string) $club['name'],
            'expectations' => $expectations,
            'league_title_clinched' => false,
            'league_title_clinched_tick' => null,
            'current' => null,
            'history' => [],
        ];
    }

    /** @param array<string, mixed> $world
     * @return array<string, mixed>
     */
    public function leagueExpectation(
        array $world,
        int $clubKey,
        ?int $targetRank = null,
        string $status = 'pending',
    ): array {
        $targetRank ??= $this->expectedRank($world, $clubKey);
        $division = $this->division($world, $clubKey);
        $divisionSize = max(1, count($division['clubs'] ?? []));
        $topHalfLimit = (int) ceil($divisionSize / 2);
        $relegationPlaces = match ($division['name'] ?? null) {
            'Euro Super League' => 0,
            'League Two' => 1,
            default => 3,
        };

        [$label, $detail] = match (true) {
            $targetRank <= 2 => [
                'Challenge for the title',
                'The board expects the club to compete at the very top of the table.',
            ],
            $targetRank <= min(6, $divisionSize) => [
                'Finish in the top six',
                'The board expects the club to remain among the division’s leading sides.',
            ],
            $targetRank <= $topHalfLimit => [
                'Secure a top-half finish',
                'The board expects a strong campaign in the upper half of the division.',
            ],
            $relegationPlaces > 0 && $targetRank >= max(1, $divisionSize - $relegationPlaces) => [
                'Avoid relegation',
                'The board’s priority is to keep the club safely in the division.',
            ],
            default => [
                'Consolidate in the division',
                'The board expects a stable, competitive league campaign.',
            ],
        };

        return $this->expectation('league', $label, $detail, $status, $targetRank);
    }

    /**
     * @param  array<string, mixed>  $world
     * @param  array<string, mixed>  $narrative
     * @return array<string, mixed>
     */
    public function recordMatch(array $world, int $clubKey, array $narrative, int $boardConfidence, int $boardChange): array
    {
        $fixture = $this->activeFixture($world);
        if ($fixture === null || ! in_array($clubKey, [(int) $fixture['home_club_key'], (int) $fixture['away_club_key']], true)) {
            return $narrative;
        }

        $isHome = (int) $fixture['home_club_key'] === $clubKey;
        $goalsFor = (int) ($isHome ? $fixture['home_goals'] : $fixture['away_goals']);
        $goalsAgainst = (int) ($isHome ? $fixture['away_goals'] : $fixture['home_goals']);
        $result = $goalsFor > $goalsAgainst ? 'win' : ($goalsFor < $goalsAgainst ? 'loss' : 'draw');
        $context = $this->tableContext($world, $clubKey);
        if (($context['kind'] ?? null) === 'champions') {
            $context['championship_clinched_now'] = ! (bool) ($narrative['league_title_clinched'] ?? false);
            $narrative['league_title_clinched'] = true;
            $narrative['league_title_clinched_tick'] ??= (int) $world['calendar']['tick'];
        }
        $profile = $world['living']['board']['chairman_profile'] ?? [];
        $clubName = (string) $world['clubs'][$clubKey]['name'];
        $opponentKey = (int) ($isHome ? $fixture['away_club_key'] : $fixture['home_club_key']);
        $opponent = (string) $world['clubs'][$opponentKey]['name'];
        $current = [
            'season' => (int) $world['calendar']['season'],
            'tick' => (int) $world['calendar']['tick'],
            'competition' => (string) ($fixture['competition'] ?? ''),
            'result' => $result,
            'opponent' => $opponent,
            'context' => $context,
            'chairman_statement' => $this->chairmanStatement($clubName, $opponent, $result, $context, $profile, $boardConfidence, $boardChange),
            'dressing_room_reaction' => $this->dressingRoomReaction($clubName, $result, $context, $boardChange),
        ];
        $narrative['expectations'] = $this->updateExpectationStatuses($world, $clubKey, $narrative['expectations'] ?? []);
        $narrative['current'] = $current;
        $narrative['history'][] = $current;
        $narrative['history'] = array_slice($narrative['history'], -20);

        return $narrative;
    }

    /** @param array<string, mixed> $world
     * @return array<string, mixed>
     */
    public function tableContext(array $world, int $clubKey): array
    {
        $division = $this->division($world, $clubKey);
        if ($division === []) {
            return ['kind' => 'none', 'label' => 'No league context', 'detail' => '', 'points_gap' => 0, 'matches_remaining' => 0];
        }
        $clubs = $division['clubs'];
        $table = $world['tables'][$clubKey];
        $rank = (int) ($table['rank'] ?? 1);
        $played = (int) ($table['played'] ?? 0);
        $points = (int) ($table['points'] ?? 0);
        $matchesRemaining = max(0, (count($clubs) - 1) * 2 - $played);
        $leagueMatches = max(0, (count($clubs) - 1) * 2);
        $leaderKey = array_find($clubs, fn (int $key): bool => (int) ($world['tables'][$key]['rank'] ?? 0) === 1) ?? $clubs[0];
        $leaderPoints = (int) ($world['tables'][$leaderKey]['points'] ?? 0);
        $runnerUpKey = array_find($clubs, fn (int $key): bool => (int) ($world['tables'][$key]['rank'] ?? 0) === 2);
        $runnerUpPoints = $runnerUpKey === null ? $points : (int) ($world['tables'][$runnerUpKey]['points'] ?? 0);
        $titleGap = $rank === 1
            ? max(0, $points - $runnerUpPoints)
            : max(0, $leaderPoints - $points);
        $titleGapLabel = "{$titleGap} ".($titleGap === 1 ? 'point' : 'points');
        $titleClinched = $rank === 1 && array_all(
            $clubs,
            function (int $key) use ($clubKey, $leagueMatches, $points, $world): bool {
                if ($key === $clubKey) {
                    return true;
                }

                $rivalPlayed = (int) ($world['tables'][$key]['played'] ?? 0);
                $rivalPoints = (int) ($world['tables'][$key]['points'] ?? 0);
                $rivalMaximum = $rivalPoints + (max(0, $leagueMatches - $rivalPlayed) * 3);

                return $rivalMaximum < $points;
            },
        );
        $divisionName = (string) ($division['name'] ?? '');
        $relegationPlaces = match ($divisionName) {
            'Euro Super League' => 0,
            'League Two' => 1,
            default => 3,
        };
        $lastSafeRank = count($clubs) - $relegationPlaces;
        $safeKey = array_find($clubs, fn (int $key): bool => (int) ($world['tables'][$key]['rank'] ?? 0) === $lastSafeRank);
        $safePoints = $safeKey === null ? $points : (int) ($world['tables'][$safeKey]['points'] ?? 0);
        $firstRelegationKey = array_find($clubs, fn (int $key): bool => (int) ($world['tables'][$key]['rank'] ?? 0) === $lastSafeRank + 1);
        $firstRelegationPoints = $firstRelegationKey === null ? $points : (int) ($world['tables'][$firstRelegationKey]['points'] ?? 0);
        $inRelegationPlaces = $rank > $lastSafeRank;
        $relegationGap = $inRelegationPlaces
            ? max(0, $safePoints - $points)
            : max(0, $points - $firstRelegationPoints);
        $europeanQualificationRank = $divisionName === 'Premier League' ? 2 : null;
        $europeanGap = 0;
        $inEuropeanPlaces = false;
        if ($europeanQualificationRank !== null) {
            $qualificationKey = array_find($clubs, fn (int $key): bool => (int) ($world['tables'][$key]['rank'] ?? 0) === $europeanQualificationRank);
            $firstOutsideKey = array_find($clubs, fn (int $key): bool => (int) ($world['tables'][$key]['rank'] ?? 0) === $europeanQualificationRank + 1);
            $qualificationPoints = $qualificationKey === null ? $points : (int) ($world['tables'][$qualificationKey]['points'] ?? 0);
            $firstOutsidePoints = $firstOutsideKey === null ? $points : (int) ($world['tables'][$firstOutsideKey]['points'] ?? 0);
            $inEuropeanPlaces = $rank <= $europeanQualificationRank;
            $europeanGap = $inEuropeanPlaces
                ? max(0, $points - $firstOutsidePoints)
                : max(0, $qualificationPoints - $points);
        }
        $promotionDivision = ! in_array($divisionName, ['Premier League', 'Euro Super League'], true);
        $promotionRank = min(3, count($clubs));
        $promotionKey = array_find($clubs, fn (int $key): bool => (int) ($world['tables'][$key]['rank'] ?? 0) === $promotionRank);
        $promotionPoints = $promotionKey === null ? $points : (int) ($world['tables'][$promotionKey]['points'] ?? 0);
        $promotionGap = max(0, $promotionPoints - $points);

        if ($titleClinched) {
            return [
                'kind' => 'champions',
                'label' => 'League champions',
                'detail' => "Champions with {$matchesRemaining} league matches remaining after building an unassailable {$titleGapLabel} lead.",
                'points_gap' => $titleGap,
                'matches_remaining' => $matchesRemaining,
                'championship_clinched_now' => false,
            ];
        }
        if ($played >= 3 && $rank <= 4 && ($rank === 1 || $titleGap <= 6)) {
            return [
                'kind' => 'title-race',
                'label' => $rank === 1 ? 'Leading the title race' : 'In the title race',
                'detail' => $rank === 1
                    ? ($titleGap === 0
                        ? "Level on points at the top with {$matchesRemaining} league matches remaining."
                        : "{$titleGapLabel} clear with {$matchesRemaining} league matches remaining.")
                    : "{$titleGapLabel} off the lead with {$matchesRemaining} league matches remaining.",
                'points_gap' => $titleGap,
                'matches_remaining' => $matchesRemaining,
            ];
        }
        if (
            $played >= 3
            && $europeanQualificationRank !== null
            && ($inEuropeanPlaces || ($rank <= $europeanQualificationRank + 3 && $europeanGap <= 10))
        ) {
            $qualificationLabel = 'European qualification places';
            $gapLabel = $europeanGap.' '.($europeanGap === 1 ? 'point' : 'points');

            return [
                'kind' => 'european-race',
                'label' => $inEuropeanPlaces ? "In the {$qualificationLabel}" : 'Chasing European qualification',
                'detail' => $inEuropeanPlaces
                    ? ($europeanGap === 0
                        ? "Holding a {$qualificationLabel} place on goal difference with {$matchesRemaining} league matches remaining."
                        : "{$gapLabel} clear of the {$qualificationLabel} line with {$matchesRemaining} league matches remaining.")
                    : ($europeanGap === 0
                        ? "Level on points with the {$qualificationLabel} line with {$matchesRemaining} league matches remaining."
                        : "{$gapLabel} short of the {$qualificationLabel} line with {$matchesRemaining} league matches remaining."),
                'points_gap' => $europeanGap,
                'matches_remaining' => $matchesRemaining,
                'is_inside_target' => $inEuropeanPlaces,
            ];
        }
        if ($played >= 3 && $promotionDivision && $rank <= $promotionRank + 3 && $promotionGap <= 6) {
            return [
                'kind' => 'promotion-race',
                'label' => $rank <= $promotionRank ? 'In the promotion places' : 'Chasing promotion',
                'detail' => $rank <= $promotionRank
                    ? "Promotion is in reach with {$matchesRemaining} league matches remaining."
                    : "{$promotionGap} points separate the club from the promotion places.",
                'points_gap' => $promotionGap,
                'matches_remaining' => $matchesRemaining,
            ];
        }
        if ($played >= 3 && $relegationPlaces > 0 && ($inRelegationPlaces || ($rank >= $lastSafeRank - 3 && $relegationGap <= 10))) {
            $gapLabel = $relegationGap.' '.($relegationGap === 1 ? 'point' : 'points');

            return [
                'kind' => 'relegation-battle',
                'label' => $inRelegationPlaces ? 'In the relegation places' : 'Above the relegation zone',
                'detail' => $inRelegationPlaces
                    ? ($relegationGap === 0
                        ? "Safety is separated only by goal difference with {$matchesRemaining} league matches remaining."
                        : "Safety is {$gapLabel} away with {$matchesRemaining} league matches remaining.")
                    : ($relegationGap === 0
                        ? "Clear of the relegation zone only on goal difference with {$matchesRemaining} league matches remaining."
                        : "The club is {$gapLabel} clear of the relegation zone with {$matchesRemaining} league matches remaining."),
                'points_gap' => $relegationGap,
                'matches_remaining' => $matchesRemaining,
                'is_inside_target' => $inRelegationPlaces,
            ];
        }

        return [
            'kind' => $rank <= max(6, (int) ceil(count($clubs) / 2)) ? 'top-half' : 'mid-table',
            'label' => $rank <= max(6, (int) ceil(count($clubs) / 2)) ? 'Pushing up the table' : 'Mid-table campaign',
            'detail' => "{$this->ordinal($rank)} place with {$matchesRemaining} league matches remaining.",
            'points_gap' => 0,
            'matches_remaining' => $matchesRemaining,
        ];
    }

    /** @return array<string, mixed> */
    private function expectation(string $category, string $label, string $detail, string $status = 'ongoing', ?int $targetRank = null): array
    {
        return array_filter([
            'category' => $category,
            'label' => $label,
            'detail' => $detail,
            'status' => $status,
            'target_rank' => $targetRank,
        ], fn (mixed $value): bool => $value !== null);
    }

    /**
     * @param  array<string, mixed>  $world
     * @param  list<array<string, mixed>>  $expectations
     * @return list<array<string, mixed>>
     */
    public function reconcileCupHonours(array $world, int $clubKey, array $expectations): array
    {
        $competitions = [...array_values($world['cups'] ?? []), ...array_values($world['european_competitions'] ?? [])];
        $wonCup = array_any($competitions, fn (array $competition): bool => ($competition['winner'] ?? null) === $clubKey);
        if (! $wonCup) {
            return $expectations;
        }

        return array_map(fn (array $expectation): array => ($expectation['category'] ?? null) === 'cups'
            ? [...$expectation, 'status' => 'achieved']
            : $expectation, $expectations);
    }

    /** @param array<string, mixed> $world
     * @param  list<array<string, mixed>>  $expectations
     * @return list<array<string, mixed>>
     */
    private function updateExpectationStatuses(array $world, int $clubKey, array $expectations): array
    {
        $rank = (int) ($world['tables'][$clubKey]['rank'] ?? 1);

        return array_map(function (array $expectation) use ($world, $rank): array {
            if (($expectation['category'] ?? null) === 'league') {
                $target = (int) ($expectation['target_rank'] ?? $rank);
                $expectation['status'] = match (true) {
                    $rank <= max(1, $target - 3) => 'exceeding',
                    $rank <= $target + 1 => 'on-track',
                    default => 'at-risk',
                };
            } elseif (($expectation['category'] ?? null) === 'finance') {
                $expectation['status'] = $this->financialStatus($world);
            }

            return $expectation;
        }, $this->reconcileCupHonours($world, $clubKey, array_values(array_filter($expectations, 'is_array'))));
    }

    /** @param array<string, mixed> $profile
     * @param  array<string, mixed>  $context
     */
    private function chairmanStatement(string $club, string $opponent, string $result, array $context, array $profile, int $confidence, int $change): string
    {
        $impatient = (int) ($profile['patience'] ?? 55) < 40;
        $ambitious = (int) ($profile['ambition'] ?? 55) >= 80;
        if ($context['kind'] === 'champions') {
            return (bool) ($context['championship_clinched_now'] ?? false)
                ? "{$club} are champions. This is a magnificent achievement for the manager, the players and every supporter."
                : 'The title has already been secured, and the champions must maintain the standards that carried them to it.';
        }
        if ($context['kind'] === 'title-race') {
            $commandingLead = str_starts_with(strtolower((string) ($context['label'] ?? '')), 'leading')
                && (int) ($context['points_gap'] ?? 0) >= 10;
            if ($commandingLead) {
                return match ($result) {
                    'win' => 'The team have strengthened an already commanding position, but the title must still be finished properly.',
                    'loss' => 'The setback is disappointing, but our commanding lead means the title remains firmly in our hands.',
                    default => 'Two points were dropped, but our commanding lead leaves us firmly in control of the title race.',
                };
            }

            return match ($result) {
                'win' => "This is the standard {$club} must maintain. The title is there to be won, but nobody will be allowed to relax.",
                'loss' => $impatient
                    ? 'A club in a title race cannot accept afternoons like this. I expect an immediate response.'
                    : 'The title race is not decided by one setback. We remain behind the manager and the players.',
                default => 'The title race remains in our hands, but fine margins now matter every week.',
            };
        }
        if ($context['kind'] === 'promotion-race') {
            return $result === 'win'
                ? 'Promotion is the opportunity in front of us. This result must become another step, not a destination.'
                : 'Our promotion objective has not changed. The response in the next match will tell us plenty.';
        }
        if ($context['kind'] === 'european-race') {
            $insidePlaces = (bool) ($context['is_inside_target'] ?? false);

            return match ($result) {
                'win' => $insidePlaces
                    ? 'European qualification is in our hands. This victory strengthens our position, but the job is not finished.'
                    : 'European football remains an achievable target. This result must be the start of a sustained push.',
                'loss' => $insidePlaces
                    ? 'Our European position has taken a setback, but we retain the opportunity to respond.'
                    : 'The route into Europe is becoming harder. The standards in the remaining matches must rise.',
                default => $insidePlaces
                    ? 'We remain in a European place, although the chasing clubs are applying pressure.'
                    : 'European qualification is still within reach, but opportunities cannot continue to pass us by.',
            };
        }
        if ($context['kind'] === 'relegation-battle') {
            $inRelegationPlaces = (bool) ($context['is_inside_target'] ?? true);
            $gap = (int) ($context['points_gap'] ?? 0);
            if (! $inRelegationPlaces && $gap >= 7) {
                return match ($result) {
                    'win' => 'That result gives the club a healthy cushion above the relegation zone. We must use it to keep moving forward.',
                    'loss' => 'The defeat is disappointing, but our position above the relegation zone means there is no cause for panic.',
                    default => 'The point preserves a useful cushion above danger, even if there was an opportunity to take more.',
                };
            }

            return match ($result) {
                'win' => 'That was a result of courage and character. The fight for safety is very much alive.',
                'loss' => $impatient || $confidence < 40
                    ? "The position is dangerous and the performance against {$opponent} was not good enough. Results must improve now."
                    : 'The situation is serious, but unity is the only way out of it. We continue to back the team.',
                default => 'Every point matters now, although draws alone will not carry us to safety.',
            };
        }
        if ($result === 'win') {
            return $ambitious
                ? "A strong victory, but ambition at {$club} means building on it immediately."
                : 'The manager and players deserve credit for a victory that moved the club forward.';
        }
        if ($result === 'loss') {
            return $impatient
                ? 'The board expects better. Standards must be restored immediately.'
                : 'We are disappointed, but the manager has the opportunity to produce the right response.';
        }
        if ($change <= -4) {
            return $impatient
                ? 'We needed more from that performance. The next match must show greater ambition.'
                : 'The point is welcome, although there is plenty to improve before the next match.';
        }

        return 'There is progress to recognise and work still to do. Our expectations remain unchanged.';
    }

    /** @param array<string, mixed> $context */
    private function dressingRoomReaction(string $club, string $result, array $context, int $change): string
    {
        if ($context['kind'] === 'champions') {
            return (bool) ($context['championship_clinched_now'] ?? false)
                ? 'Jubilant players celebrated becoming league champions together before dedicating the title to the supporters.'
                : 'The champions remain determined to finish their title-winning season with the authority expected of them.';
        }
        if ($context['kind'] === 'title-race') {
            $commandingLead = str_starts_with(strtolower((string) ($context['label'] ?? '')), 'leading')
                && (int) ($context['points_gap'] ?? 0) >= 10;
            if ($commandingLead) {
                return match ($result) {
                    'win' => 'The players welcomed another decisive step while senior figures warned that the title is not won until it is secured.',
                    'loss' => 'The dressing room was frustrated by defeat but calm about the commanding advantage still protecting the title lead.',
                    default => 'The players were frustrated by the draw without losing sight of the commanding cushion they have built at the top.',
                };
            }

            return match ($result) {
                'win' => 'The dressing room was jubilant but focused: players spoke about finishing the job rather than celebrating early.',
                'loss' => 'The room fell quiet after the whistle, with senior players demanding the defeat becomes a turning point in the title race.',
                default => 'Players left frustrated by two dropped points but adamant that the title remains within reach.',
            };
        }
        if ($context['kind'] === 'promotion-race') {
            return $result === 'win'
                ? 'Belief is rising inside the dressing room, where promotion is now discussed as a target rather than a dream.'
                : 'The players remain united, though the sense of a missed promotion opportunity was impossible to hide.';
        }
        if ($context['kind'] === 'european-race') {
            $insidePlaces = (bool) ($context['is_inside_target'] ?? false);

            return match ($result) {
                'win' => $insidePlaces
                    ? 'The players celebrated another step towards European qualification while insisting the place still has to be earned.'
                    : 'Belief in European qualification grew inside the dressing room after a result that closed the gap.',
                'loss' => $insidePlaces
                    ? 'The players were frustrated at giving the European challengers encouragement, but remain confident in their position.'
                    : 'The room was subdued after a missed opportunity to close on the European places.',
                default => $insidePlaces
                    ? 'The players know their European place remains vulnerable and left focused on protecting it in the next match.'
                    : 'The squad remain convinced Europe is attainable, despite frustration at two points left behind.',
            };
        }
        if ($context['kind'] === 'relegation-battle') {
            $inRelegationPlaces = (bool) ($context['is_inside_target'] ?? true);
            $gap = (int) ($context['points_gap'] ?? 0);
            if (! $inRelegationPlaces && $gap >= 7) {
                return $result === 'loss'
                    ? 'The dressing room was disappointed by defeat, but senior players stressed that the survival cushion remains valuable.'
                    : 'The players welcomed another result that keeps meaningful distance between the club and the relegation zone.';
            }

            return match ($result) {
                'win' => 'Relief swept through the dressing room and the players believe the escape is on.',
                'loss' => 'The dressing room was sombre, with senior players calling for calm and collective responsibility in the survival fight.',
                default => 'The players welcomed the point but know the survival battle still demands victories.',
            };
        }
        if ($result === 'win') {
            return "The {$club} players praised the collective performance and the mood inside the room was buoyant.";
        }
        if ($result === 'loss' && $change <= -3) {
            return 'There were honest words between the players after the match, with nobody attempting to hide from a poor performance.';
        }

        return $result === 'draw'
            ? 'The dressing room reaction was mixed: satisfaction at the resilience, frustration at the opportunity left behind.'
            : 'The players were disappointed but determined to respond together in the next match.';
    }

    /** @param array<string, mixed> $world
     * @return array<string, mixed>
     */
    private function division(array $world, int $clubKey): array
    {
        return current(array_filter(
            $world['divisions'],
            fn (array $division): bool => in_array($clubKey, $division['clubs'], true),
        )) ?: [];
    }

    /** @param array<string, mixed> $world */
    private function expectedRank(array $world, int $clubKey): int
    {
        $division = $this->division($world, $clubKey);
        $clubKeys = $division['clubs'] ?? [$clubKey];
        usort($clubKeys, fn (int $left, int $right): int => (int) ($world['clubs'][$right]['strength'] ?? 0) <=> (int) ($world['clubs'][$left]['strength'] ?? 0));

        return (int) array_search($clubKey, $clubKeys, true) + 1;
    }

    /** @param array<string, mixed> $world */
    private function financialStatus(array $world): string
    {
        $budget = (int) ($world['economy']['wage_budget_minor_units'] ?? 0);
        $payroll = (int) ($world['economy']['weekly_payroll_minor_units'] ?? 0);

        return $budget > 0 && $payroll > $budget ? 'at-risk' : 'on-track';
    }

    /** @param array<string, mixed> $world
     * @return array<string, mixed>|null
     */
    private function activeFixture(array $world): ?array
    {
        $index = $world['active_fixture_index'] ?? null;

        return is_int($index) && is_array($world['fixtures'][$index] ?? null) ? $world['fixtures'][$index] : null;
    }

    private function deepRival(string $club): ?string
    {
        foreach (self::DEEP_RIVALRIES as [$first, $second]) {
            if ($club === $first) {
                return $second;
            }
            if ($club === $second) {
                return $first;
            }
        }

        return null;
    }

    private function ordinal(int $value): string
    {
        $remainder = $value % 100;
        $suffix = $remainder >= 11 && $remainder <= 13
            ? 'th'
            : match ($value % 10) {
                1 => 'st', 2 => 'nd', 3 => 'rd', default => 'th',
            };

        return $value.$suffix;
    }
}
