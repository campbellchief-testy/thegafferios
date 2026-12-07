<?php

namespace App\Domain\Football;

use App\Domain\Football\Match\AttemptOutcome;
use App\Domain\Football\Match\AttemptResolver;
use App\Domain\Football\Match\GoalPatternResolver;
use App\Domain\Football\Match\GoalType;
use App\Domain\Football\Match\MatchSimulator;

final class MatchEngine implements MatchSimulator
{
    private const MAX_RED_CARDS_PER_SIDE = 2;

    public function __construct(
        private readonly LineupValidator $lineups,
        private readonly TeamStrengthCalculator $strengths,
        private readonly AttemptResolver $attempts,
        private readonly ClubColourResolver $clubColours,
        private readonly GoalPatternResolver $goalPatterns,
    ) {}

    /**
     * @param  array<string, mixed>  $world
     * @param  array{starting: list<int>, bench: list<int>, formation: string, mentality?: string, tactics?: array<string, string>, individual_tactics?: array<int|string, array<string, string>>, planned_substitutions?: list<array<string, int>>, user_controlled?: bool}  $homeSelection
     * @param  array{starting: list<int>, bench: list<int>, formation: string, mentality?: string, tactics?: array<string, string>, individual_tactics?: array<int|string, array<string, string>>, planned_substitutions?: list<array<string, int>>, user_controlled?: bool}  $awaySelection
     * @param  null|array{first_leg_home: int, first_leg_away: int}  $twoLegContext
     * @return array<string, mixed>
     */
    public function play(array $world, int $homeClubKey, int $awayClubKey, array $homeSelection, array $awaySelection, int $seed, bool $knockout = false, ?array $twoLegContext = null): array
    {
        $this->lineups->validate($world, $homeClubKey, $homeSelection['starting'], $homeSelection['bench'], $homeSelection['formation']);
        $this->lineups->validate($world, $awayClubKey, $awaySelection['starting'], $awaySelection['bench'], $awaySelection['formation']);
        $homeTactics = TeamTactics::normalize($homeSelection['tactics'] ?? []);
        $awayTactics = TeamTactics::normalize($awaySelection['tactics'] ?? []);
        $homeStrength = $this->strengths->calculate($world, $homeSelection['starting'], $homeSelection['formation'], true, $homeTactics, $homeSelection['individual_tactics'] ?? []);
        $awayStrength = $this->strengths->calculate($world, $awaySelection['starting'], $awaySelection['formation'], false, $awayTactics, $awaySelection['individual_tactics'] ?? []);
        $rng = new SeededRandom($seed);
        $scoringVariance = $rng->between(-14, 20);
        $players = array_column($world['players'], null, 'player_key');
        $clubs = $world['clubs'];
        $onPitch = ['home' => $homeSelection['starting'], 'away' => $awaySelection['starting']];
        $formationRoles = [
            'home' => array_combine($homeSelection['starting'], FormationRoles::for($homeSelection['formation'])),
            'away' => array_combine($awaySelection['starting'], FormationRoles::for($awaySelection['formation'])),
        ];
        $benches = ['home' => $homeSelection['bench'], 'away' => $awaySelection['bench']];
        $scores = ['home' => 0, 'away' => 0];
        $possessionSequences = ['home' => 0, 'away' => 0];
        $possessionTime = ['home' => 0, 'away' => 0];
        $previousPossessionSide = null;
        $timeline = [];
        $yellowCards = [];
        $redCards = ['home' => 0, 'away' => 0];
        $injuryCount = 0;
        $actionNumber = 0;
        $previousActionId = null;
        $periods = 6;
        for ($phase = 1; $phase <= $periods; $phase++) {
            if ($phase === 5 && $scores['home'] !== $scores['away']) {
                $trailingSide = $scores['home'] < $scores['away'] ? 'home' : 'away';
                $playerKey = $onPitch[$trailingSide][0];
                $action = $this->action(++$actionNumber, $phase, 61, $trailingSide, 'tactical-change', 'major', $playerKey, $players, $clubs[$trailingSide === 'home' ? $homeClubKey : $awayClubKey]['name'], $rng, previousActionId: $previousActionId, fatigue: 2, onPitch: $onPitch, formationRoles: $formationRoles);
                $action['decision'] = 'attacking';
                $action['assistant_decision'] = true;
                $timeline[] = $action;
                $previousActionId = $action['action_id'];
            }
            for ($possession = 1; $possession <= 4; $possession++) {
                $minute = min(90, ($phase - 1) * 15 + $possession * 3);
                $scoreAdjustment = $scores['home'] <=> $scores['away'];
                $fatiguePenalty = max(0, $phase - 3) * 2;
                $homeControl = $this->homePossessionControl(
                    $homeStrength,
                    $awayStrength,
                    $homeTactics,
                    $awayTactics,
                    (string) ($homeSelection['mentality'] ?? 'balanced'),
                    (string) ($awaySelection['mentality'] ?? 'balanced'),
                    count($onPitch['home']),
                    count($onPitch['away']),
                    $scoreAdjustment,
                    $phase,
                    $previousPossessionSide,
                );
                $side = ($rng->next() >> 8) < (int) round($homeControl * 2.55) ? 'home' : 'away';
                $roll = $rng->between(0, 99);
                $outcome = $this->outcome($roll);
                $sideTactics = $side === 'home' ? $homeTactics : $awayTactics;
                $opponentTactics = $side === 'home' ? $awayTactics : $homeTactics;
                if (($sideTactics['aggression'] ?? null) === 'go-in-hard' && $roll >= 58 && $roll < 63) {
                    $outcome = match ($roll) {
                        61 => 'yellow-card',
                        62 => 'red-card',
                        default => 'foul',
                    };
                }
                if (($sideTactics['aggression'] ?? null) === 'avoid-injury' && $outcome === 'injury') {
                    $outcome = 'build-up';
                }
                if ($outcome === 'injury') {
                    if ($injuryCount >= 3) {
                        $outcome = 'build-up';
                    } else {
                        $injuryCount++;
                    }
                }
                if (($opponentTactics['offside'] ?? null) === 'offside-trap' && $roll >= 63 && $roll < 67) {
                    $outcome = 'offside';
                }
                $importance = match ($outcome) {
                    'goal', 'red-card', 'injury' => 'critical',
                    'save', 'yellow-card' => 'major',
                    'corner', 'foul', 'offside' => 'promising',
                    default => 'routine',
                };
                $playerKey = $this->participant($onPitch[$side], $players, $formationRoles[$side], $outcome, $rng);
                $cardReason = null;
                if ($outcome === 'yellow-card') {
                    if (($yellowCards[$playerKey] ?? 0) > 0) {
                        if ($redCards[$side] < self::MAX_RED_CARDS_PER_SIDE) {
                            $outcome = 'red-card';
                            $importance = 'critical';
                            $cardReason = 'second-yellow';
                            $redCards[$side]++;
                        } else {
                            $outcome = 'foul';
                            $importance = 'promising';
                        }
                    } else {
                        $yellowCards[$playerKey] = 1;
                        $cardReason = 'caution';
                    }
                } elseif ($outcome === 'red-card') {
                    if ($redCards[$side] < self::MAX_RED_CARDS_PER_SIDE) {
                        $cardReason = 'direct-red';
                        $redCards[$side]++;
                    } elseif (($yellowCards[$playerKey] ?? 0) === 0) {
                        $outcome = 'yellow-card';
                        $importance = 'major';
                        $yellowCards[$playerKey] = 1;
                        $cardReason = 'caution';
                    } else {
                        $outcome = 'foul';
                        $importance = 'promising';
                    }
                }
                $chanceType = null;
                $chanceRng = null;
                $consumeLegacyAssistDraw = false;
                if (in_array($outcome, ['goal', 'save'], true)) {
                    $chanceRng = SeededRandom::named($seed, 'chance-pattern:'.($actionNumber + 1));
                    $chanceType = $this->goalPatterns->select($sideTactics, $formationRoles[$side], $chanceRng);
                    $attack = $side === 'home' ? $homeStrength['attack'] : $awayStrength['attack'];
                    $defence = $side === 'home' ? $awayStrength['defence'] : $homeStrength['defence'];
                    $sideStrength = $side === 'home' ? $homeStrength : $awayStrength;
                    $opponentStrength = $side === 'home' ? $awayStrength : $homeStrength;
                    $chanceCreationModifier = $this->chanceCreationModifier($sideStrength, $opponentStrength);
                    // Consume the established attempt stream even when this
                    // chance becomes a penalty, so a spot kick does not
                    // reshuffle every later incident in the match.
                    $attemptOutcome = $this->attempts->resolve(
                        attemptStrength: max(1, 148 + $scoringVariance + $attack + ($chanceCreationModifier * 2)),
                        blockStrength: max(1, 28 + intdiv($defence, 3)),
                        accuracyStrength: max(64, min(240, 174 + intdiv($attack - $defence, 2) + ($chanceCreationModifier * 2))),
                        goalkeeperStrength: max(1, 92 + intdiv($defence, 2)),
                        rng: $rng,
                        deflectionCanBecomeOwnGoal: true,
                    );
                    if ($chanceType === GoalType::Penalty) {
                        $playerKey = $this->bestSpecialistParticipant($onPitch[$side], $players, 'Penalty taking', $chanceRng);
                        $opponent = $side === 'home' ? 'away' : 'home';
                        $attemptOutcome = $this->penaltyAttemptOutcome(
                            $playerKey,
                            $onPitch[$opponent],
                            $formationRoles[$opponent],
                            $players,
                            $chanceRng,
                        );
                    }
                    $consumeLegacyAssistDraw = in_array($attemptOutcome, [AttemptOutcome::Goal, AttemptOutcome::OwnGoal], true);
                    $chanceSuppressed = $chanceType !== GoalType::Penalty
                        && $this->chanceIsSuppressed($chanceCreationModifier, $seed, $actionNumber + 1);
                    if ($chanceSuppressed) {
                        $outcome = 'build-up';
                        $importance = 'routine';
                        $chanceType = null;
                    } else {
                        $outcome = $attemptOutcome->value;
                        $importance = match ($attemptOutcome) {
                            AttemptOutcome::Goal, AttemptOutcome::OwnGoal => 'critical',
                            AttemptOutcome::Saved, AttemptOutcome::Post, AttemptOutcome::Crossbar => 'major',
                            default => 'promising',
                        };
                        if ($consumeLegacyAssistDraw) {
                            $scores[$side]++;
                        }
                    }
                }
                if (AttemptOutcome::tryFrom($outcome) !== null && $chanceType === null) {
                    $chanceRng = SeededRandom::named($seed, 'chance-pattern:'.($actionNumber + 1));
                    $chanceType = $this->goalPatterns->select($sideTactics, $formationRoles[$side], $chanceRng);
                    if ($chanceType->isDirectFreeKick()) {
                        $playerKey = $this->bestSpecialistParticipant($onPitch[$side], $players, 'Free-kick taking', $chanceRng);
                    }
                }
                $this->recordPossession(
                    $possessionSequences,
                    $possessionTime,
                    $side,
                    $sideTactics,
                    $opponentTactics,
                    $outcome,
                    $scoreAdjustment,
                );
                $previousPossessionSide = $side;
                $action = $this->action(++$actionNumber, $phase, $minute, $side, $outcome, $importance, $playerKey, $players, $clubs[$side === 'home' ? $homeClubKey : $awayClubKey]['name'], $rng, previousActionId: $previousActionId, fatigue: $fatiguePenalty, onPitch: $onPitch, formationRoles: $formationRoles);
                if ($cardReason !== null) {
                    $action['card_reason'] = $cardReason;
                }
                if ($chanceType !== null) {
                    // Preserve the established result stream: legacy goal assists
                    // consumed one draw here, while pattern detail uses its own
                    // named stream so it cannot change later match outcomes.
                    if ($consumeLegacyAssistDraw) {
                        $rng->between(0, count($onPitch[$side]) - 2);
                    }
                    $action = $this->withChancePattern(
                        $action,
                        $chanceType,
                        $onPitch[$side],
                        $formationRoles[$side],
                        $players,
                        $playerKey,
                        $chanceRng,
                    );
                    if ($chanceType === GoalType::Penalty) {
                        $missType = match ($outcome) {
                            AttemptOutcome::Goal->value => null,
                            AttemptOutcome::Saved->value => 'saved',
                            default => $outcome,
                        };
                        $direction = $chanceRng->between(0, 1) === 0 ? -1 : 1;
                        $target = $this->penaltyTarget($missType === null, $missType, $direction);
                        $action['actor_position'] = ['x' => 88, 'y' => 50];
                        $action['ball_from'] = ['x' => 88, 'y' => 50];
                        $action['ball_to'] = $target;
                        $action['penalty_miss_type'] = $missType;
                        $rebound = $this->penaltyReboundTarget($missType, $direction, $target);
                        if ($rebound !== null) {
                            $action['penalty_rebound_to'] = $rebound;
                        }
                    }
                } elseif ($consumeLegacyAssistDraw) {
                    // A tactically disconnected attack still consumes the
                    // legacy result stream before the chance is discarded.
                    $rng->between(0, count($onPitch[$side]) - 2);
                }
                $timeline[] = $action;
                $previousActionId = $action['action_id'];
                if ($outcome === 'foul') {
                    $freeKickTaker = $this->specialistParticipant($onPitch[$side], $players, 'Free-kick taking', $rng);
                    $freeKick = $this->action(++$actionNumber, $phase, $minute, $side, 'free-kick', 'promising', $freeKickTaker, $players, $clubs[$side === 'home' ? $homeClubKey : $awayClubKey]['name'], $rng, previousActionId: $previousActionId, fatigue: $fatiguePenalty, onPitch: $onPitch, formationRoles: $formationRoles);
                    $timeline[] = $freeKick;
                    $previousActionId = $freeKick['action_id'];
                }
                if ($outcome === 'red-card' && count($onPitch[$side]) > 7) {
                    $onPitch[$side] = array_values(array_diff($onPitch[$side], [$playerKey]));
                    unset($formationRoles[$side][$playerKey]);
                }
            }
            if ($phase === 4) {
                foreach (['home' => $homeSelection, 'away' => $awaySelection] as $side => $selection) {
                    $hasUserPlan = is_array($selection['planned_substitutions'] ?? null)
                        && $selection['planned_substitutions'] !== [];
                    if (($selection['user_controlled'] ?? false) && ! $hasUserPlan) {
                        continue;
                    }
                    if ($benches[$side] !== []) {
                        $outIndex = array_key_last($onPitch[$side]);
                        if (! is_int($outIndex)) {
                            continue;
                        }
                        $out = $onPitch[$side][$outIndex];
                        $in = array_shift($benches[$side]);
                        $onPitch[$side][$outIndex] = $in;
                        $formationRoles[$side][$in] = $formationRoles[$side][$out];
                        unset($formationRoles[$side][$out]);
                        $action = $this->action(++$actionNumber, $phase, 65, $side, 'substitution', 'major', $in, $players, $clubs[$side === 'home' ? $homeClubKey : $awayClubKey]['name'], $rng, $out, $previousActionId, 2, $onPitch, $formationRoles);
                        $timeline[] = $action;
                        $previousActionId = $action['action_id'];
                    }
                }
            }
            if (in_array($phase, [3, 6], true)) {
                $action = $this->action(++$actionNumber, $phase, $phase === 3 ? 45 : 90, 'home', 'stoppage', 'routine', $onPitch['home'][0], $players, $clubs[$homeClubKey]['name'], $rng, previousActionId: $previousActionId, fatigue: max(0, $phase - 3) * 2, onPitch: $onPitch, formationRoles: $formationRoles);
                $timeline[] = $action;
                $previousActionId = $action['action_id'];
            }
        }
        $extraTime = false;
        $requiresDecider = function () use (&$scores, $knockout, $twoLegContext): bool {
            return $twoLegContext === null
                ? $knockout && $scores['home'] === $scores['away']
                : TwoLegTie::state($twoLegContext, $scores['home'], $scores['away'])['needs_decider'];
        };
        if ($requiresDecider()) {
            $extraTime = true;
            $action = $this->action(++$actionNumber, 7, 90, 'home', 'extra-time-start', 'major', $onPitch['home'][0], $players, $clubs[$homeClubKey]['name'], $rng, previousActionId: $previousActionId, fatigue: 8, onPitch: $onPitch, formationRoles: $formationRoles);
            $timeline[] = $action;
            $previousActionId = $action['action_id'];
            for ($phase = 7; $phase <= 8; $phase++) {
                $scoreAdjustment = $scores['home'] <=> $scores['away'];
                $homeControl = $this->homePossessionControl(
                    $homeStrength,
                    $awayStrength,
                    $homeTactics,
                    $awayTactics,
                    (string) ($homeSelection['mentality'] ?? 'balanced'),
                    (string) ($awaySelection['mentality'] ?? 'balanced'),
                    count($onPitch['home']),
                    count($onPitch['away']),
                    $scoreAdjustment,
                    $phase,
                    $previousPossessionSide,
                );
                $side = ($rng->next() >> 8) < (int) round($homeControl * 2.55) ? 'home' : 'away';
                $playerKey = $this->participant($onPitch[$side], $players, $formationRoles[$side], 'goal', $rng);
                $sideStrength = $side === 'home' ? $homeStrength : $awayStrength;
                $opponentStrength = $side === 'home' ? $awayStrength : $homeStrength;
                $extraTimeGoalThreshold = max(8, min(40, 24 + $this->chanceCreationModifier($sideStrength, $opponentStrength)));
                $outcome = $rng->between(0, 99) < $extraTimeGoalThreshold ? 'goal' : 'save';
                $scores[$side] += (int) ($outcome === 'goal');
                $sideTactics = $side === 'home' ? $homeTactics : $awayTactics;
                $opponentTactics = $side === 'home' ? $awayTactics : $homeTactics;
                $chanceRng = SeededRandom::named($seed, 'chance-pattern:'.($actionNumber + 1));
                $chanceType = $this->goalPatterns->select($sideTactics, $formationRoles[$side], $chanceRng);
                if ($chanceType->isDirectFreeKick()) {
                    $playerKey = $this->bestSpecialistParticipant($onPitch[$side], $players, 'Free-kick taking', $chanceRng);
                }
                $this->recordPossession(
                    $possessionSequences,
                    $possessionTime,
                    $side,
                    $sideTactics,
                    $opponentTactics,
                    $outcome,
                    $scoreAdjustment,
                );
                $previousPossessionSide = $side;
                $action = $this->action(++$actionNumber, $phase, 90 + ($phase - 6) * 15, $side, $outcome, $outcome === 'goal' ? 'critical' : 'major', $playerKey, $players, $clubs[$side === 'home' ? $homeClubKey : $awayClubKey]['name'], $rng, previousActionId: $previousActionId, fatigue: 8, onPitch: $onPitch, formationRoles: $formationRoles);
                $action = $this->withChancePattern(
                    $action,
                    $chanceType,
                    $onPitch[$side],
                    $formationRoles[$side],
                    $players,
                    $playerKey,
                    $chanceRng,
                );
                $timeline[] = $action;
                $previousActionId = $action['action_id'];
            }
        }
        $penalties = null;
        if ($requiresDecider()) {
            $penalties = $this->shootout($rng, $onPitch, $players, $formationRoles, $seed);
            foreach ($penalties['kicks'] as $kick) {
                $side = $kick['side'];
                $playerKey = $kick['player_key'];
                $action = $this->action(++$actionNumber, 8, 120, $side, $kick['scored'] ? 'penalty-kick-scored' : 'penalty-kick-missed', 'critical', $playerKey, $players, $clubs[$side === 'home' ? $homeClubKey : $awayClubKey]['name'], $rng, previousActionId: $previousActionId, fatigue: 10, onPitch: $onPitch, formationRoles: $formationRoles);
                $penaltySpot = ['x' => 88, 'y' => 50];
                $target = $this->penaltyTarget(
                    $kick['scored'],
                    $kick['miss_type'],
                    $kick['miss_direction'],
                );
                $action['actor_position'] = $penaltySpot;
                $action['ball_from'] = $penaltySpot;
                $action['ball_to'] = $target;
                if (! $kick['scored']) {
                    $action['penalty_miss_type'] = $kick['miss_type'];
                    $rebound = $this->penaltyReboundTarget($kick['miss_type'], $kick['miss_direction'], $target);
                    if ($rebound !== null) {
                        $action['penalty_rebound_to'] = $rebound;
                    }
                }
                $action['player_positions'] = $this->penaltyShootoutPositions(
                    $action['player_positions'],
                    $onPitch,
                    $players,
                    $formationRoles,
                    $playerKey,
                    $side,
                );
                $action['penalty_kick_number'] = $kick['kick_number'];
                $action['penalty_round'] = $kick['round'];
                $action['penalty_sudden_death'] = $kick['sudden_death'];
                $action['penalties_home'] = $kick['home'];
                $action['penalties_away'] = $kick['away'];
                $timeline[] = $action;
                $previousActionId = $action['action_id'];
            }
            $winningSide = $penalties['winner'];
            $playerKey = $this->participant($onPitch[$winningSide], $players, $formationRoles[$winningSide], 'goal', $rng);
            $action = $this->action(++$actionNumber, 8, 120, $winningSide, 'penalty-shootout', 'critical', $playerKey, $players, $clubs[$winningSide === 'home' ? $homeClubKey : $awayClubKey]['name'], $rng, previousActionId: $previousActionId, fatigue: 10, onPitch: $onPitch, formationRoles: $formationRoles);
            $action['penalties_home'] = $penalties['home'];
            $action['penalties_away'] = $penalties['away'];
            $action['shootout_winner'] = $penalties['winner'];
            $timeline[] = $action;
        }

        $participants = array_values(array_unique([
            ...$homeSelection['starting'],
            ...$awaySelection['starting'],
            ...$onPitch['home'],
            ...$onPitch['away'],
        ]));

        $statistics = $this->statistics($timeline, $possessionSequences, $possessionTime);

        return $this->result($world, $homeClubKey, $awayClubKey, $scores, $timeline, $statistics, $homeStrength, $awayStrength, $knockout || $twoLegContext !== null, $extraTime, $penalties, $rng->state(), $participants);
    }

    /**
     * @param  list<array<string, mixed>>  $timeline
     * @param  array{home: int, away: int}  $possessionSequences
     * @param  array{home: int, away: int}  $possessionTime
     * @return array{home: array<string, int>, away: array<string, int>}
     */
    private function statistics(array $timeline, array $possessionSequences, array $possessionTime): array
    {
        $totalPossessionTime = array_sum($possessionTime);
        $homePossession = $totalPossessionTime === 0
            ? 50
            : (int) round($possessionTime['home'] * 100 / $totalPossessionTime);
        $statistics = [
            'home' => $this->emptyStatistics($homePossession, $possessionSequences['home']),
            'away' => $this->emptyStatistics(100 - $homePossession, $possessionSequences['away']),
        ];

        $shotOutcomes = array_map(fn (AttemptOutcome $outcome): string => $outcome->value, AttemptOutcome::cases());
        foreach ($timeline as $action) {
            $side = $action['side'] === 'home' ? 'home' : 'away';
            $opponent = $side === 'home' ? 'away' : 'home';
            $outcome = $action['outcome'];
            if (in_array($outcome, $shotOutcomes, true)) {
                $statistics[$side]['shots']++;
                if (in_array($outcome, ['goal', 'own-goal', 'save'], true)) {
                    $statistics[$side]['shots_on_target']++;
                } elseif (in_array($outcome, ['over', 'wide', 'post', 'crossbar'], true)) {
                    $statistics[$side]['shots_off_target']++;
                } else {
                    $statistics[$side]['blocked_shots']++;
                }
                $statistics[$side]['hit_woodwork'] += (int) in_array($outcome, ['post', 'crossbar'], true);
                $statistics[$opponent]['saves'] += (int) ($outcome === 'save');
            }
            $statistics[$side]['corners'] += (int) ($outcome === 'corner');
            $statistics[$side]['offsides'] += (int) ($outcome === 'offside');
            $statistics[$side]['fouls'] += (int) in_array($outcome, ['foul', 'yellow-card', 'red-card'], true);
            $statistics[$side]['yellow_cards'] += (int) ($outcome === 'yellow-card' || ($action['card_reason'] ?? null) === 'second-yellow');
            $statistics[$side]['red_cards'] += (int) ($outcome === 'red-card');
        }

        return $statistics;
    }

    /** @return array<string, int> */
    private function emptyStatistics(int $possession, int $possessionSequences): array
    {
        return [
            'possession' => $possession,
            'possession_sequences' => $possessionSequences,
            'shots' => 0,
            'shots_on_target' => 0,
            'shots_off_target' => 0,
            'blocked_shots' => 0,
            'hit_woodwork' => 0,
            'corners' => 0,
            'offsides' => 0,
            'fouls' => 0,
            'yellow_cards' => 0,
            'red_cards' => 0,
            'saves' => 0,
        ];
    }

    /**
     * @param  array<int, int>  $playerKeys
     * @param  array<int, array<string, mixed>>  $players
     * @param  array<int, Position>  $formationRoles
     */
    private function participant(array $playerKeys, array $players, array $formationRoles, string $outcome, SeededRandom $rng): int
    {
        $eligible = array_values(array_filter($playerKeys, function (int $key) use ($players, $formationRoles, $outcome): bool {
            if (! in_array($outcome, ['goal', 'save'], true)) {
                return true;
            }

            $assignedRole = $formationRoles[$key] ?? Position::from((string) $players[$key]['position']);

            return $assignedRole !== Position::Goalkeeper
                && $players[$key]['position'] !== Position::Goalkeeper->value;
        }));

        if ($outcome === 'injury') {
            $weighted = [];
            foreach ($eligible as $key) {
                $risk = 1 + intdiv(max(0, 255 - (int) $players[$key]['fitness']), 40);
                $weighted = [...$weighted, ...array_fill(0, $risk, $key)];
            }

            return $weighted[$rng->between(0, count($weighted) - 1)];
        }

        if ($outcome === 'goal') {
            $weighted = [];
            foreach ($eligible as $key) {
                $profile = PlayerSkillProfile::forPlayer($players[$key]);
                $weight = $this->skillWeight((string) ($profile['Shooting accuracy'] ?? 'Good'));
                $weighted = [...$weighted, ...array_fill(0, $weight, $key)];
            }

            return $weighted[$rng->between(0, count($weighted) - 1)];
        }

        return $eligible[$rng->between(0, count($eligible) - 1)];
    }

    private function outcome(int $roll): string
    {
        return match (true) {
            $roll < 22 => 'goal', $roll < 36 => 'save', $roll < 42 => 'corner',
            $roll < 45 => 'offside', $roll < 51 => 'foul', $roll < 56 => 'yellow-card',
            $roll === 56 => 'red-card', $roll === 57 => 'injury', default => 'build-up',
        };
    }

    /**
     * @param  array<string, mixed>  $attackingStrength
     * @param  array<string, mixed>  $defendingStrength
     */
    private function chanceCreationModifier(array $attackingStrength, array $defendingStrength): int
    {
        return max(-12, min(12,
            (int) ($attackingStrength['tactical_profile']['chance_creation'] ?? 0)
            + (int) ($defendingStrength['tactical_profile']['defensive_exposure'] ?? 0),
        ));
    }

    private function chanceIsSuppressed(int $chanceCreationModifier, int $seed, int $actionNumber): bool
    {
        if ($chanceCreationModifier >= 0) {
            return false;
        }

        return SeededRandom::named($seed, 'tactical-chance:'.$actionNumber)
            ->between(1, 12) <= abs($chanceCreationModifier);
    }

    private function mentality(string $mentality): int
    {
        return match ($mentality) {
            'defensive' => -8, 'cautious' => -4, 'attacking' => 5, 'all-out' => 9, default => 0,
        };
    }

    /**
     * @param  array{midfield: int, tactical_profile?: array{control: int}}  $homeStrength
     * @param  array{midfield: int, tactical_profile?: array{control: int}}  $awayStrength
     * @param  array<string, string>  $homeTactics
     * @param  array<string, string>  $awayTactics
     */
    private function homePossessionControl(array $homeStrength, array $awayStrength, array $homeTactics, array $awayTactics, string $homeMentality, string $awayMentality, int $homePlayers, int $awayPlayers, int $scoreAdjustment, int $phase, ?string $previousSide): int
    {
        $control = 52
            + intdiv($homeStrength['midfield'] - $awayStrength['midfield'], 8)
            + $this->tacticalControl($homeTactics)
            - $this->tacticalControl($awayTactics)
            + (int) ($homeStrength['tactical_profile']['control'] ?? 0)
            - (int) ($awayStrength['tactical_profile']['control'] ?? 0)
            + intdiv($this->mentality($homeMentality) - $this->mentality($awayMentality), 4)
            + ($homePlayers - $awayPlayers) * 3
            - $scoreAdjustment * min(4, max(0, $phase - 3));

        if ($previousSide === 'home') {
            $control += $this->retention($homeTactics, $awayTactics);
        } elseif ($previousSide === 'away') {
            $control -= $this->retention($awayTactics, $homeTactics);
        }

        return max(30, min(70, $control));
    }

    /** @param array<string, string> $tactics */
    private function tacticalControl(array $tactics): int
    {
        return (($tactics['possession'] ?? 'keep-ball') === 'keep-ball' ? 4 : -2)
            + (($tactics['passing'] ?? 'short-passes') === 'short-passes' ? 3 : -3)
            + (($tactics['defence'] ?? 'half-pitch') === 'full-pitch' ? 2 : 0)
            + (($tactics['positioning'] ?? 'stay-back') === 'stay-back' ? 1 : -1);
    }

    /**
     * @param  array<string, string>  $tactics
     * @param  array<string, string>  $opponentTactics
     */
    private function retention(array $tactics, array $opponentTactics): int
    {
        $retention = 1
            + (($tactics['possession'] ?? 'keep-ball') === 'keep-ball' ? 2 : 0)
            + (($tactics['passing'] ?? 'short-passes') === 'short-passes' ? 1 : 0)
            - (($opponentTactics['defence'] ?? 'half-pitch') === 'full-pitch' ? 1 : 0);

        return max(0, min(4, $retention));
    }

    /**
     * Every sequence contains contested transition time for both teams. The
     * team in control then receives additional time according to its tempo,
     * passing plan, the opponent's press and the state of the match.
     *
     * @param  array{home: int, away: int}  $sequences
     * @param  array{home: int, away: int}  $possessionTime
     * @param  'home'|'away'  $side
     * @param  array<string, string>  $tactics
     * @param  array<string, string>  $opponentTactics
     */
    private function recordPossession(array &$sequences, array &$possessionTime, string $side, array $tactics, array $opponentTactics, string $outcome, int $scoreAdjustment): void
    {
        if ($side === 'home') {
            $sequences['home']++;
        } else {
            $sequences['away']++;
        }
        $possessionTime['home'] += 7;
        $possessionTime['away'] += 7;

        $duration = 6
            + (($tactics['possession'] ?? 'keep-ball') === 'keep-ball' ? 2 : -1)
            + (($tactics['passing'] ?? 'short-passes') === 'short-passes' ? 1 : -1)
            - (($opponentTactics['defence'] ?? 'half-pitch') === 'full-pitch' ? 1 : 0)
            + ($outcome === 'build-up' ? 2 : 0);
        $sideLeading = ($side === 'home' && $scoreAdjustment > 0)
            || ($side === 'away' && $scoreAdjustment < 0);
        $sideTrailing = ($side === 'home' && $scoreAdjustment < 0)
            || ($side === 'away' && $scoreAdjustment > 0);
        if ($sideLeading && ($tactics['positioning'] ?? 'stay-back') === 'stay-back') {
            $duration++;
        } elseif ($sideTrailing && ($tactics['positioning'] ?? 'stay-back') === 'push-forward') {
            $duration--;
        }

        if ($side === 'home') {
            $possessionTime['home'] += max(3, min(11, $duration));
        } else {
            $possessionTime['away'] += max(3, min(11, $duration));
        }
    }

    /**
     * @param  array<int, array<string, mixed>>  $players
     * @param  array{home?: list<int>, away?: list<int>}  $onPitch
     * @param  array{home?: array<int, Position>, away?: array<int, Position>}  $formationRoles
     * @return array<string, mixed>
     */
    private function action(int $number, int $phase, int $minute, string $side, string $outcome, string $importance, int $playerKey, array $players, string $clubName, SeededRandom $rng, ?int $replacedPlayerKey = null, ?string $previousActionId = null, int $fatigue = 0, array $onPitch = [], array $formationRoles = []): array
    {
        $zone = ['defensive third', 'middle third', 'attacking third', 'penalty area'][$rng->between(0, 3)];
        $direction = $side === 'home' ? 1 : -1;
        $zoneX = match ($zone) {
            'defensive third' => 27,
            'middle third' => 50,
            'attacking third' => 72,
            default => 88,
        };
        $actorX = $side === 'home' ? $zoneX : 100 - $zoneX;
        $actorY = 18 + ($rng->next() % 65);
        $target = $this->targetCoordinates($outcome, $actorX, $actorY, $direction);

        return [
            'action_id' => sprintf('A%03d', $number), 'possession_id' => sprintf('P%03d', (int) ceil($number / 2)),
            'previous_action_id' => $previousActionId, 'simulation_tick' => $number, 'phase' => $phase, 'minute' => $minute,
            'period' => $phase <= 3 ? 'first-half' : ($phase <= 6 ? 'second-half' : 'extra-time'),
            'side' => $side, 'club_name' => $clubName, 'player_key' => $playerKey,
            'primary_player_id' => $playerKey, 'commentary_id' => $this->commentaryId($outcome),
            'player_name' => $players[$playerKey]['name'], 'replaced_player_key' => $replacedPlayerKey,
            'replaced_player_name' => $replacedPlayerKey === null ? null : $players[$replacedPlayerKey]['name'],
            'zone' => $zone,
            'actor_position' => ['x' => $actorX, 'y' => $actorY],
            'ball_from' => ['x' => $actorX, 'y' => $actorY],
            'ball_to' => $target,
            'player_positions' => $this->playerPositions($onPitch, $players, $formationRoles, $playerKey, $side, $actorX, $actorY, $target, $number),
            'restart' => match ($outcome) {
                'corner' => 'corner', 'foul', 'yellow-card', 'red-card' => 'free-kick', 'offside' => 'offside', default => null
            },
            'chance_quality' => match ($importance) {
                'critical' => 'clear-cut', 'major' => 'good', 'promising' => 'half-chance', default => 'none'
            },
            'fatigue_penalty' => $fatigue, 'outcome' => $outcome, 'importance' => $importance,
        ];
    }

    /**
     * @param  array{home?: list<int>, away?: list<int>}  $onPitch
     * @param  array<int, array<string, mixed>>  $players
     * @param  array{home?: array<int, Position>, away?: array<int, Position>}  $formationRoles
     * @param  array{x: int, y: int}  $target
     * @return list<array{player_key: int, player_name: string, assigned_role: string, side: string, x: int, y: int, active: bool, energy: int, state: int}>
     */
    private function playerPositions(array $onPitch, array $players, array $formationRoles, int $activePlayerKey, string $actionSide, int $actorX, int $actorY, array $target, int $tick): array
    {
        $positions = [];
        foreach (['home', 'away'] as $side) {
            $roleOccurrences = [];
            foreach ($onPitch[$side] ?? [] as $index => $key) {
                $role = $formationRoles[$side][$key] ?? Position::from((string) $players[$key]['position']);
                $occurrence = $roleOccurrences[$role->value] ?? 0;
                $roleOccurrences[$role->value] = $occurrence + 1;
                [$ownX, $baseY] = $this->formationAnchor($role, $occurrence);
                $baseX = $side === 'home' ? $ownX : 100 - $ownX;
                $baseY = $side === 'home' ? $baseY : 100 - $baseY;
                $goalkeeper = $role === Position::Goalkeeper;
                $active = $key === $activePlayerKey;
                $reactingGoalkeeper = $goalkeeper && $side !== $actionSide
                    && in_array($target['x'], [3, 97], true);
                $inPossession = $side === $actionSide;
                $xInfluence = $goalkeeper ? 0.04 : ($inPossession ? 0.34 : 0.22);
                $yInfluence = $goalkeeper ? 0.08 : ($inPossession ? 0.28 : 0.22);
                $strideX = $goalkeeper ? 0 : (($tick + $index * 2 + ($side === 'home' ? 0 : 1)) % 5) - 2;
                $strideY = $goalkeeper ? 0 : (($tick * 2 + $index * 3 + ($side === 'home' ? 1 : 3)) % 7) - 3;
                $x = $active ? $actorX : (int) round($baseX + ($target['x'] - $baseX) * $xInfluence + $strideX);
                $y = $active ? $actorY : (int) round($baseY + ($target['y'] - $baseY) * $yInfluence + $strideY);
                if ($reactingGoalkeeper) {
                    $x = $side === 'home' ? 8 : 92;
                    $y = max(38, min(62, $target['y']));
                }
                $positions[] = [
                    'player_key' => $key,
                    'player_name' => (string) $players[$key]['name'],
                    'assigned_role' => $this->roleAbbreviation($role),
                    'side' => $side,
                    'x' => max(3, min(97, $x)),
                    'y' => max(7, min(93, $y)),
                    'active' => $active,
                    'energy' => max(0, 255 - $tick - ($active ? 3 : 0)),
                    'state' => $active ? 5 : 0,
                ];
            }
        }

        return $positions;
    }

    /** @return array{int, int} */
    private function formationAnchor(Position $role, int $occurrence): array
    {
        return match ($role) {
            Position::Goalkeeper => [6, 50],
            Position::LeftBack => [23, 18],
            Position::RightBack => [23, 82],
            Position::CentreBack => [23, [36, 64, 50][$occurrence] ?? 50],
            Position::DefensiveMidfield => [38, $occurrence === 0 ? 42 : 58],
            Position::LeftMidfield => [48, 18],
            Position::RightMidfield => [48, 82],
            Position::CentreMidfield => [49, [32, 68, 50][$occurrence] ?? 50],
            Position::AttackingMidfield => [61, $occurrence === 0 ? 40 : 60],
            Position::LeftWing => [70, 16],
            Position::RightWing => [70, 84],
            Position::CentreForward => [74, $occurrence === 0 ? 42 : 58],
            Position::Striker => [79, $occurrence === 0 ? 39 : 61],
        };
    }

    private function roleAbbreviation(Position $role): string
    {
        return match ($role) {
            Position::Goalkeeper => 'GK',
            Position::LeftBack => 'LB',
            Position::RightBack => 'RB',
            Position::CentreBack => 'CB',
            Position::DefensiveMidfield => 'DM',
            Position::LeftMidfield => 'LM',
            Position::RightMidfield => 'RM',
            Position::CentreMidfield => 'CM',
            Position::AttackingMidfield => 'AM',
            Position::LeftWing => 'LW',
            Position::RightWing => 'RW',
            Position::CentreForward => 'CF',
            Position::Striker => 'ST',
        };
    }

    /** @return array{x: int, y: int} */
    private function targetCoordinates(string $outcome, int $actorX, int $actorY, int $direction): array
    {
        return match ($outcome) {
            'goal', 'save', 'penalty-kick-scored' => ['x' => $direction === 1 ? 97 : 3, 'y' => 50],
            'penalty-kick-missed' => ['x' => $direction === 1 ? 97 : 3, 'y' => 35],
            'corner' => ['x' => $direction === 1 ? 97 : 3, 'y' => $actorY < 50 ? 4 : 96],
            'substitution' => ['x' => 50, 'y' => 96],
            'stoppage' => ['x' => 50, 'y' => 50],
            default => [
                'x' => max(3, min(97, $actorX + $direction * 13)),
                'y' => max(5, min(95, $actorY + (($actorY % 23) - 11))),
            ],
        };
    }

    private function commentaryId(string $outcome): int
    {
        return match ($outcome) {
            'goal' => 38,
            'own-goal' => 39,
            'save' => 29,
            'post' => 26,
            'crossbar' => 27,
            'blocked' => 30,
            'deflected' => 31,
            'over' => 40,
            'wide' => 41,
            'corner' => 45,
            'free-kick' => 58,
            'offside' => 54,
            'foul' => 53,
            'yellow-card' => 50,
            'red-card' => 51,
            'injury' => 52,
            'substitution' => 0,
            'stoppage' => 64,
            default => 25,
        };
    }

    /**
     * @param  array{home: list<int>, away: list<int>}  $onPitch
     * @param  array<int, array<string, mixed>>  $players
     * @param  array{home: array<int, Position>, away: array<int, Position>}  $formationRoles
     * @return array{home: int, away: int, winner: string, sudden_death: bool, kicks: list<array{side: string, player_key: int, scored: bool, miss_type: null|string, miss_direction: int, kick_number: int, round: int, sudden_death: bool, home: int, away: int}>}
     */
    private function shootout(SeededRandom $rng, array $onPitch, array $players, array $formationRoles, int $seed): array
    {
        $home = 0;
        $away = 0;
        $kicks = [];
        $kickNumber = 0;
        $takers = [];
        $goalkeeperStrengths = [];
        foreach (['home', 'away'] as $side) {
            $goalkeeper = array_find(
                $onPitch[$side],
                fn (int $key): bool => ($formationRoles[$side][$key] ?? Position::from((string) $players[$key]['position'])) === Position::Goalkeeper,
            ) ?? $onPitch[$side][0];
            $takers[$side] = array_values(array_filter(
                $onPitch[$side],
                fn (int $key): bool => $key !== $goalkeeper,
            ));
            $takers[$side] = $takers[$side] === [] ? [$goalkeeper] : $takers[$side];
            usort($takers[$side], fn (int $left, int $right): int => $this->skillWeight((string) PlayerSkillProfile::forPlayer($players[$right])['Penalty taking']) <=> $this->skillWeight((string) PlayerSkillProfile::forPlayer($players[$left])['Penalty taking']));
            $goalkeeperStrengths[$side] = $this->skillWeight((string) PlayerSkillProfile::forPlayer($players[$goalkeeper])['Penalty stopping']);
        }
        $shootoutDecided = false;
        $kicksTaken = ['home' => 0, 'away' => 0];
        for ($kick = 0; $kick < 5 && ! $shootoutDecided; $kick++) {
            foreach (['home', 'away'] as $side) {
                $playerKey = $takers[$side][$kick % count($takers[$side])];
                $opponent = $side === 'home' ? 'away' : 'home';
                $takingStrength = $this->skillWeight((string) PlayerSkillProfile::forPlayer($players[$playerKey])['Penalty taking']);
                $chance = max(48, min(92, 70 + $takingStrength * 3 - $goalkeeperStrengths[$opponent] * 2));
                $scored = $rng->between(0, 99) < $chance;
                $home += (int) ($side === 'home' && $scored);
                $away += (int) ($side === 'away' && $scored);
                $kicksTaken[$side]++;
                $kickNumber++;
                $miss = $this->penaltyMissPresentation($seed, $kickNumber, $side, $playerKey, $scored);
                $kicks[] = ['side' => $side, 'player_key' => $playerKey, 'scored' => $scored, ...$miss, 'kick_number' => $kickNumber, 'round' => $kick + 1, 'sudden_death' => false, 'home' => $home, 'away' => $away];

                $homeCanReach = $home + (5 - $kicksTaken['home']);
                $awayCanReach = $away + (5 - $kicksTaken['away']);
                $shootoutDecided = $home > $awayCanReach || $away > $homeCanReach;
                if ($shootoutDecided) {
                    break;
                }
            }
        }
        $suddenDeath = ! $shootoutDecided && $home === $away;
        $round = 5;
        while ($suddenDeath && $home === $away) {
            $round++;
            foreach (['home', 'away'] as $side) {
                $playerKey = $takers[$side][($round - 1) % count($takers[$side])];
                $opponent = $side === 'home' ? 'away' : 'home';
                $takingStrength = $this->skillWeight((string) PlayerSkillProfile::forPlayer($players[$playerKey])['Penalty taking']);
                $chance = max(48, min(92, 70 + $takingStrength * 3 - $goalkeeperStrengths[$opponent] * 2));
                $scored = $rng->between(0, 99) < $chance;
                $home += (int) ($side === 'home' && $scored);
                $away += (int) ($side === 'away' && $scored);
                $kickNumber++;
                $miss = $this->penaltyMissPresentation($seed, $kickNumber, $side, $playerKey, $scored);
                $kicks[] = ['side' => $side, 'player_key' => $playerKey, 'scored' => $scored, ...$miss, 'kick_number' => $kickNumber, 'round' => $round, 'sudden_death' => true, 'home' => $home, 'away' => $away];
            }
        }

        return ['home' => $home, 'away' => $away, 'winner' => $home > $away ? 'home' : 'away', 'sudden_death' => $suddenDeath, 'kicks' => $kicks];
    }

    /**
     * @param  list<int>  $defendingPlayerKeys
     * @param  array<int, Position>  $defendingRoles
     * @param  array<int, array<string, mixed>>  $players
     */
    private function penaltyAttemptOutcome(int $takerKey, array $defendingPlayerKeys, array $defendingRoles, array $players, SeededRandom $rng): AttemptOutcome
    {
        $goalkeeperKey = array_find(
            $defendingPlayerKeys,
            fn (int $key): bool => ($defendingRoles[$key] ?? Position::from((string) $players[$key]['position'])) === Position::Goalkeeper,
        ) ?? $defendingPlayerKeys[0];
        $takingStrength = $this->skillWeight((string) PlayerSkillProfile::forPlayer($players[$takerKey])['Penalty taking']);
        $goalkeeperStrength = $this->skillWeight((string) PlayerSkillProfile::forPlayer($players[$goalkeeperKey])['Penalty stopping']);
        $scoringChance = max(58, min(91, 74 + $takingStrength * 2 - $goalkeeperStrength));
        if ($rng->between(0, 99) < $scoringChance) {
            return AttemptOutcome::Goal;
        }

        $missRoll = $rng->between(0, 99);

        return match (true) {
            $missRoll < 48 => AttemptOutcome::Saved,
            $missRoll < 65 => AttemptOutcome::Post,
            $missRoll < 77 => AttemptOutcome::Crossbar,
            $missRoll < 90 => AttemptOutcome::Over,
            default => AttemptOutcome::Wide,
        };
    }

    /** @return array{miss_type: null|string, miss_direction: int} */
    private function penaltyMissPresentation(int $seed, int $kickNumber, string $side, int $playerKey, bool $scored): array
    {
        if ($scored) {
            return ['miss_type' => null, 'miss_direction' => 0];
        }

        $rng = SeededRandom::named($seed, "penalty-miss:{$kickNumber}:{$side}:{$playerKey}");
        $roll = $rng->between(0, 99);
        $missType = match (true) {
            $roll < 45 => 'saved',
            $roll < 63 => 'post',
            $roll < 75 => 'crossbar',
            $roll < 90 => 'over',
            default => 'wide',
        };

        return [
            'miss_type' => $missType,
            'miss_direction' => $rng->between(0, 1) === 0 ? -1 : 1,
        ];
    }

    /** @return array{x: int, y: int} */
    private function penaltyTarget(bool $scored, ?string $missType, int $direction): array
    {
        if ($scored) {
            return ['x' => 97, 'y' => 50];
        }

        return match ($missType) {
            'saved' => ['x' => 96, 'y' => 50 + $direction * 7],
            'post' => ['x' => 97, 'y' => 50 + $direction * 12],
            'crossbar' => ['x' => 97, 'y' => 50],
            'over' => ['x' => 99, 'y' => 50 + $direction * 5],
            'wide' => ['x' => 97, 'y' => 50 + $direction * 16],
            default => ['x' => 97, 'y' => 50 + $direction * 16],
        };
    }

    /**
     * @param  array{x: int, y: int}  $target
     * @return null|array{x: int, y: int}
     */
    private function penaltyReboundTarget(?string $missType, int $direction, array $target): ?array
    {
        return match ($missType) {
            'post' => ['x' => 91, 'y' => max(4, min(96, $target['y'] + $direction * 8))],
            'crossbar' => ['x' => 92, 'y' => 50 + $direction * 7],
            default => null,
        };
    }

    private function skillWeight(string $skill): int
    {
        return match ($skill) {
            'Ace' => 10,
            'Supremo' => 9,
            'Superb' => 8,
            'Excellent' => 7,
            'Very good' => 6,
            'Good' => 5,
            'Not bad' => 4,
            'Bad' => 3,
            'Terrible' => 2,
            default => 1,
        };
    }

    /**
     * @param  list<int>  $playerKeys
     * @param  array<int, array<string, mixed>>  $players
     */
    private function specialistParticipant(array $playerKeys, array $players, string $skill, SeededRandom $rng): int
    {
        $outfield = array_values(array_filter($playerKeys, fn (int $key): bool => $players[$key]['position'] !== Position::Goalkeeper->value));
        $candidates = $outfield === [] ? $playerKeys : $outfield;
        $weighted = [];
        foreach ($candidates as $key) {
            $profile = PlayerSkillProfile::forPlayer($players[$key]);
            $weight = $this->skillWeight((string) ($profile[$skill] ?? 'Good'));
            $weighted = [...$weighted, ...array_fill(0, $weight, $key)];
        }

        return $weighted[$rng->between(0, count($weighted) - 1)];
    }

    /**
     * @param  list<int>  $playerKeys
     * @param  array<int, array<string, mixed>>  $players
     */
    private function bestSpecialistParticipant(array $playerKeys, array $players, string $skill, SeededRandom $rng): int
    {
        $outfield = array_values(array_filter($playerKeys, fn (int $key): bool => $players[$key]['position'] !== Position::Goalkeeper->value));
        $candidates = $outfield === [] ? $playerKeys : $outfield;
        if ($candidates === []) {
            throw new \LogicException('A direct free kick requires an available player.');
        }
        $ratings = [];
        foreach ($candidates as $key) {
            $profile = PlayerSkillProfile::forPlayer($players[$key]);
            $ratings[$key] = $this->skillWeight((string) ($profile[$skill] ?? 'Good'));
        }
        $bestRating = max($ratings);
        $specialists = array_keys(array_filter($ratings, fn (int $rating): bool => $rating === $bestRating));

        return $specialists[$rng->between(0, count($specialists) - 1)];
    }

    /**
     * @param  array<string, mixed>  $action
     * @param  list<int>  $playerKeys
     * @param  array<int, Position>  $roles
     * @param  array<int, array<string, mixed>>  $players
     * @return array<string, mixed>
     */
    private function withChancePattern(
        array $action,
        GoalType $chanceType,
        array $playerKeys,
        array $roles,
        array $players,
        int $scorerKey,
        SeededRandom $rng,
    ): array {
        $action['chance_type'] = $chanceType->value;
        $action['chance_type_label'] = $chanceType->label();
        if (in_array($action['outcome'], ['goal', 'own-goal'], true)) {
            $action['goal_type'] = $chanceType->value;
            $action['goal_type_label'] = $chanceType->label();
        }
        $assistKey = $this->goalPatterns->assistPlayerKey($chanceType, $playerKeys, $roles, $scorerKey, $rng);
        if ($assistKey !== null) {
            $action['assist_player_key'] = $assistKey;
            $action['assist_player_name'] = $players[$assistKey]['name'];
        }

        return $action;
    }

    /**
     * @param  list<array{player_key: int, player_name: string, assigned_role: string, side: string, x: int, y: int, active: bool}>  $positions
     * @param  array{home: list<int>, away: list<int>}  $onPitch
     * @param  array<int, array<string, mixed>>  $players
     * @param  array{home: array<int, Position>, away: array<int, Position>}  $formationRoles
     * @return list<array{player_key: int, player_name: string, assigned_role: string, side: string, x: int, y: int, active: bool}>
     */
    private function penaltyShootoutPositions(array $positions, array $onPitch, array $players, array $formationRoles, int $takerKey, string $takingSide): array
    {
        $goalkeepers = [];
        foreach (['home', 'away'] as $side) {
            $goalkeeperKey = array_find(
                $onPitch[$side],
                fn (int $playerKey): bool => ($formationRoles[$side][$playerKey] ?? Position::from((string) $players[$playerKey]['position'])) === Position::Goalkeeper,
            );
            $goalkeeperKey ??= $onPitch[$side][0] ?? null;
            $goalkeepers[$side] = $goalkeeperKey;
        }

        $defendingSide = $takingSide === 'home' ? 'away' : 'home';
        $queueIndexes = ['home' => 0, 'away' => 0];

        return array_map(function (array $position) use (&$queueIndexes, $takerKey, $goalkeepers, $defendingSide, $takingSide): array {
            $playerKey = $position['player_key'];
            if ($playerKey === $goalkeepers[$defendingSide]) {
                return array_merge($position, ['x' => 94, 'y' => 50]);
            }
            if ($playerKey === $goalkeepers[$takingSide]) {
                return array_merge($position, ['x' => 84, 'y' => 78]);
            }

            $side = $position['side'];
            $queueIndex = $queueIndexes[$side]++;
            if ($playerKey === $takerKey) {
                return array_merge($position, ['x' => 88, 'y' => 50]);
            }

            $queueColumn = intdiv($queueIndex, 5);

            return array_merge($position, [
                'x' => $side === 'home' ? 43 - $queueColumn * 4 : 57 + $queueColumn * 4,
                'y' => 26 + ($queueIndex % 5) * 12,
            ]);
        }, $positions);
    }

    /**
     * @param  array<string, mixed>  $world
     * @param  array<string, int>  $scores
     * @param  list<array<string, mixed>>  $timeline
     * @param  array<string, mixed>  $statistics
     * @param  array<string, mixed>  $homeStrength
     * @param  array<string, mixed>  $awayStrength
     * @param  null|array<string, mixed>  $penalties
     * @param  list<int>  $participants
     * @return array<string, mixed>
     */
    private function result(array $world, int $homeClubKey, int $awayClubKey, array $scores, array $timeline, array $statistics, array $homeStrength, array $awayStrength, bool $knockout, bool $extraTime, ?array $penalties, int $finalSeed, array $participants): array
    {
        $players = array_column($world['players'], null, 'player_key');
        $goals = array_values(array_filter($timeline, fn (array $action): bool => in_array($action['outcome'], ['goal', 'own-goal'], true)));
        $eventScore = [
            'home' => count(array_filter($goals, fn (array $goal): bool => $goal['side'] === 'home')),
            'away' => count(array_filter($goals, fn (array $goal): bool => $goal['side'] === 'away')),
        ];
        if ($eventScore !== $scores) {
            throw new \LogicException('Authoritative score and accepted scoring events have diverged.');
        }
        $cards = array_values(array_filter($timeline, fn (array $action): bool => in_array($action['outcome'], ['yellow-card', 'red-card'], true)));
        $injuries = array_values(array_filter($timeline, fn (array $action): bool => $action['outcome'] === 'injury'));
        $substitutions = array_values(array_filter($timeline, fn (array $action): bool => $action['outcome'] === 'substitution'));
        $shockResult = ($awayStrength['raw_total'] > $homeStrength['raw_total'] + 12 && $scores['home'] > $scores['away'])
            || ($homeStrength['raw_total'] > $awayStrength['raw_total'] + 12 && $scores['away'] > $scores['home']);
        $assistantDecisions = array_values(array_filter($timeline, fn (array $action): bool => ($action['assistant_decision'] ?? false) === true));
        $assists = array_values(array_filter(array_map(fn (array $goal): ?array => isset($goal['assist_player_key']) ? ['player_key' => $goal['assist_player_key'], 'player_name' => $goal['assist_player_name'], 'minute' => $goal['minute']] : null, $goals)));
        $ratings = [];
        foreach ($participants as $playerKey) {
            $involvement = count(array_filter($timeline, fn (array $action): bool => $action['player_key'] === $playerKey));
            $clubKey = (int) $players[$playerKey]['club_key'];
            $isHomePlayer = $clubKey === $homeClubKey;
            $goalsFor = $isHomePlayer ? $scores['home'] : $scores['away'];
            $goalsAgainst = $isHomePlayer ? $scores['away'] : $scores['home'];
            $position = (string) $players[$playerKey]['position'];
            $defensivePlayer = in_array($position, [
                Position::Goalkeeper->value,
                Position::LeftBack->value,
                Position::RightBack->value,
                Position::CentreBack->value,
            ], true);
            $rating = PlayerMatchRating::calculate(
                $involvement,
                count(array_filter($goals, fn (array $goal): bool => $goal['player_key'] === $playerKey)),
                count(array_filter($assists, fn (array $assist): bool => $assist['player_key'] === $playerKey)),
                $goalsFor <=> $goalsAgainst,
                $goalsAgainst,
                $defensivePlayer,
                $goalsAgainst === 0,
                count(array_filter($cards, fn (array $card): bool => $card['player_key'] === $playerKey && $card['outcome'] === 'yellow-card')),
                count(array_filter($cards, fn (array $card): bool => $card['player_key'] === $playerKey && $card['outcome'] === 'red-card')),
            );
            $ratings[] = [
                'player_key' => $playerKey,
                'player_name' => $players[$playerKey]['name'],
                'club_name' => $world['clubs'][$clubKey]['name'],
                'rating_tenths' => $rating,
            ];
        }
        usort($ratings, fn (array $left, array $right): int => [$right['rating_tenths'], -$right['player_key']] <=> [$left['rating_tenths'], -$left['player_key']]);

        return [
            'ruleset' => (string) ($world['match_ruleset'] ?? 'legacy_reconstructed_v1'),
            'result_source' => 'engine_final_state',
            'home_club' => $world['clubs'][$homeClubKey]['name'], 'away_club' => $world['clubs'][$awayClubKey]['name'],
            'home_goals' => $scores['home'], 'away_goals' => $scores['away'], 'extra_time' => $extraTime,
            'resolution' => [
                'mode' => $knockout ? 'knockout' : 'draw_allowed',
                'extra_time_on_draw' => $knockout,
                'penalties_after_extra_time' => $knockout,
                'extra_time_played' => $extraTime,
                'decided_by_penalties' => $penalties !== null,
            ],
            'shock_result' => $shockResult,
            'penalties' => $penalties, 'timeline' => $timeline, 'statistics' => $statistics,
            'goals' => $goals, 'assists' => $assists, 'cards' => $cards, 'injuries' => $injuries, 'substitutions' => $substitutions,
            'assistant_decisions' => $assistantDecisions,
            'ratings' => $ratings, 'man_of_the_match' => $ratings[0], 'final_seed' => $finalSeed,
            'team_colours' => $this->clubColours->forMatch(
                $world['clubs'][$homeClubKey]['colours'] ?? $this->clubColours->forClub((string) $world['clubs'][$homeClubKey]['source_name']),
                $world['clubs'][$awayClubKey]['colours'] ?? $this->clubColours->forClub((string) $world['clubs'][$awayClubKey]['source_name']),
                (string) $world['clubs'][$homeClubKey]['source_name'],
                (string) $world['clubs'][$awayClubKey]['source_name'],
            ),
            'frames' => $this->frames($timeline),
            'decision_boundaries' => [['phase' => 3, 'minute' => 45], ['phase' => 4, 'minute' => 60], ['phase' => 5, 'minute' => 75]],
            'resume_tokens' => ['half-time' => hash('sha256', $finalSeed.':3'), 'sixty-minutes' => hash('sha256', $finalSeed.':4'), 'seventy-five-minutes' => hash('sha256', $finalSeed.':5')],
            'diagnostics' => ['home' => $homeStrength, 'away' => $awayStrength],
        ];
    }

    /**
     * @param  list<array<string, mixed>>  $timeline
     * @return list<array<string, mixed>>
     */
    private function frames(array $timeline): array
    {
        return array_map(function (array $action): array {
            $positions = $action['player_positions'];
            $active = array_find($positions, fn (array $position): bool => $position['active']);

            return [
                'tick' => $action['simulation_tick'],
                'match_second' => $action['minute'] * 60,
                'phase' => $action['phase'],
                'ball' => [
                    'x' => $action['ball_to']['x'],
                    'y' => $action['ball_to']['y'],
                    'z' => in_array($action['outcome'], ['cross', 'clearance', 'goal', 'save'], true) ? 1 : 0,
                    'state' => $action['restart'] === null ? 'in-flight' : 'dead',
                    'controlling_player_key' => $active['player_key'] ?? null,
                ],
                'players' => array_map(fn (array $position): array => [
                    'player_key' => $position['player_key'],
                    'x' => $position['x'],
                    'y' => $position['y'],
                    'facing' => $position['side'] === 'home' ? 0 : 180,
                    'state' => $position['state'],
                    'energy' => $position['energy'],
                    'assigned_role' => $position['assigned_role'],
                ], $positions),
            ];
        }, $timeline);
    }
}
