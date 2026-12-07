<?php

namespace App\Domain\Football\Match;

use App\Domain\Football\FormationRoles;
use App\Domain\Football\MatchEngine;
use App\Domain\Football\Position;
use App\Domain\Football\SeededRandom;
use App\Domain\Football\TeamTactics;

final class SpatialMatchEngine implements MatchSimulator
{
    private const TICKS_PER_MATCH_SECOND = 10;

    private const FRAME_INTERVAL_TICKS = 300;

    private const PLAY_FRAME_INTERVAL_TICKS = 5;

    private const PLAY_APPROACH_TICKS = 20;

    private const BACKGROUND_TARGET_INTERVAL_TICKS = 10;

    private const PLAY_TARGET_INTERVAL_TICKS = 2;

    public function __construct(
        private readonly MatchEngine $compatibilityEngine,
        private readonly FormationShape $formations,
        private readonly MovementResolver $movement,
        private readonly SpatialPossessionResolver $possessions,
        private readonly GoalChancePositioner $goalChances,
        private readonly GoalSequencePlanner $goalSequences,
        private readonly TacticalPositioning $positioning,
        private readonly ManMarkingAssignments $marking,
    ) {}

    /**
     * @param  array<string, mixed>  $world
     * @param  array{starting: list<int>, bench: list<int>, formation: string, mentality?: string, tactics?: array<string, string>, individual_tactics?: array<int|string, array<string, string>>, compact_frames?: bool, planned_substitutions?: list<array<string, int>>, user_controlled?: bool}  $homeSelection
     * @param  array{starting: list<int>, bench: list<int>, formation: string, mentality?: string, tactics?: array<string, string>, individual_tactics?: array<int|string, array<string, string>>, compact_frames?: bool, planned_substitutions?: list<array<string, int>>, user_controlled?: bool}  $awaySelection
     * @param  null|array{first_leg_home: int, first_leg_away: int}  $twoLegContext
     * @return array<string, mixed>
     */
    public function play(array $world, int $homeClubKey, int $awayClubKey, array $homeSelection, array $awaySelection, int $seed, bool $knockout = false, ?array $twoLegContext = null): array
    {
        $result = $this->compatibilityEngine->play(
            $world,
            $homeClubKey,
            $awayClubKey,
            $homeSelection,
            $awaySelection,
            $seed,
            $knockout,
            $twoLegContext,
        );
        $timeline = $this->plannedSubstitutionTimeline(
            $result['timeline'],
            $homeSelection,
            $awaySelection,
            $world,
        );
        // The compatibility result carries a complete legacy replay. Spatial
        // playback replaces it, so release those large nested arrays before
        // accumulating the new frames rather than holding both replays at once.
        unset(
            $result['timeline'],
            $result['frames'],
            $result['goals'],
            $result['cards'],
            $result['injuries'],
            $result['substitutions'],
        );
        $playersByKey = array_column($world['players'], null, 'player_key');
        $fitnessByKey = array_column($world['players'], 'fitness', 'player_key');
        $homeTactics = TeamTactics::normalize($homeSelection['tactics'] ?? []);
        $awayTactics = TeamTactics::normalize($awaySelection['tactics'] ?? []);
        $compactFrames = (bool) ($homeSelection['compact_frames'] ?? false);
        $livePlayers = $this->initialPlayers($homeSelection, $awaySelection, $homeTactics, $awayTactics);
        $firstHome = $homeSelection['starting'][0];
        $ball = BallState::controlled($firstHome, $livePlayers[$firstHome]->x, $livePlayers[$firstHome]->y, 0);
        $frames = [$this->frame(0, 1, $ball, $livePlayers, $compactFrames)];
        $currentTick = 0;
        $currentPhase = 1;
        $spatialTimeline = [];
        $spatialRng = new SeededRandom((int) $result['final_seed']);

        foreach ($timeline as $action) {
            $actionPhase = (int) $action['phase'];
            if ($this->endsSwapped($currentPhase) !== $this->endsSwapped($actionPhase)) {
                $this->swapEnds($livePlayers, $ball);
                $frames[] = $this->frame($currentTick, $actionPhase, $ball, $livePlayers, $compactFrames);
            }
            $currentPhase = $actionPhase;
            $actionTick = $this->actionTick($action, $currentTick);
            $actionSide = (string) $action['side'];
            $actionPlayerKey = (int) $action['player_key'];
            if (! isset($livePlayers[$actionPlayerKey]) && ($action['outcome'] ?? null) === 'substitution') {
                $this->applySubstitution($livePlayers, $action, $homeSelection, $awaySelection, $homeTactics, $awayTactics);
            }
            if (! isset($livePlayers[$actionPlayerKey])) {
                $replacement = $this->nearestPlayer($livePlayers, $ball->x, $ball->y, $actionSide);
                $actionPlayerKey = $replacement->playerKey;
                $action['player_key'] = $actionPlayerKey;
                $action['primary_player_id'] = $actionPlayerKey;
                $action['player_name'] = (string) $playersByKey[$actionPlayerKey]['name'];
            }
            $actor = $livePlayers[$actionPlayerKey];
            $individual = $actionSide === 'home'
                ? ($homeSelection['individual_tactics'][$actionPlayerKey] ?? [])
                : ($awaySelection['individual_tactics'][$actionPlayerKey] ?? []);
            $actorTactics = array_merge($actionSide === 'home' ? $homeTactics : $awayTactics, $individual);
            $opponentTactics = $actionSide === 'home' ? $awayTactics : $homeTactics;
            $attackDirection = $this->attackDirection($actionSide, $actionPhase);
            $decision = $action['outcome'] === 'build-up'
                ? $this->possessions->resolve(
                    $actor,
                    $livePlayers,
                    $playersByKey,
                    $actorTactics,
                    $opponentTactics,
                    $attackDirection,
                    $spatialRng,
                )
                : null;
            $goalOrigin = AttemptOutcome::tryFrom((string) $action['outcome']) !== null
                ? $this->goalChances->origin($action, $attackDirection)
                : null;
            $goalSequence = $goalOrigin === null
                ? null
                : $this->goalSequences->plan($action, $livePlayers, $goalOrigin, $attackDirection);
            $targetX = $decision === null ? $this->actionTargetX($action) : $decision['target_x'];
            $targetY = $decision === null ? $this->toCentimetresY((int) $action['ball_to']['y']) : $decision['target_y'];
            $finalAttempt = null;
            if ($goalSequence !== null) {
                $finalAttempt = end($goalSequence['steps']);
                if ($finalAttempt === false) {
                    throw new \LogicException('A chance sequence requires a final attempt.');
                }
                $targetX = $finalAttempt['target_x'];
                $targetY = $finalAttempt['target_y'];
            }
            $trajectoryAction = $decision === null ? $this->trajectoryAction((string) $action['outcome']) : $decision['action']->value;
            $goalStageSchedule = [];
            $goalApproachDuration = self::PLAY_APPROACH_TICKS;
            if ($goalSequence !== null) {
                foreach ($goalSequence['positions'] as $playerKey => $position) {
                    if (! isset($livePlayers[$playerKey])) {
                        continue;
                    }
                    $goalApproachDuration = max(
                        $goalApproachDuration,
                        (int) ceil(Pitch::distance(
                            $livePlayers[$playerKey]->x,
                            $livePlayers[$playerKey]->y,
                            $position['x'],
                            $position['y'],
                        ) / 24),
                    );
                }
                $sequenceDuration = array_sum(array_column($goalSequence['steps'], 'duration'))
                    + max(0, count($goalSequence['steps']) - 1) * 2;
                $actionTick = max($actionTick, $currentTick + $goalApproachDuration + $sequenceDuration);
                $goalStageSchedule = $this->goalStageSchedule($goalSequence, $actionTick);
            }
            $trajectoryStartX = $goalOrigin['x'] ?? $ball->x;
            $trajectoryStartY = $goalOrigin['y'] ?? $ball->y;
            $launchTick = $goalStageSchedule === []
                ? max($currentTick + 1, $actionTick - $this->trajectoryDuration($trajectoryStartX, $trajectoryStartY, $targetX, $targetY, $decision['action'] ?? null, $actorTactics))
                : $goalStageSchedule[array_key_last($goalStageSchedule)]['launch_tick'];
            $setupPassTick = null;
            if ($goalSequence === null && $trajectoryAction === 'shot' && $ball->ownerKey !== $actor->playerKey && $launchTick - $currentTick >= 10) {
                $setupDuration = max(6, min(16, $this->trajectoryDuration($ball->x, $ball->y, $actor->x, $actor->y)));
                $setupPassTick = max($currentTick + 1, $launchTick - $setupDuration - 1);
            }
            $possessionControlTick = null;
            $possessionSetupTick = null;
            $carryTarget = null;
            if ($decision !== null) {
                $possessionControlTick = max($currentTick + 1, $launchTick - $decision['release_delay_ticks']);
                if ($ball->ownerKey !== $actor->playerKey && $possessionControlTick - $currentTick >= 5) {
                    $setupDuration = min(8, max(4, $possessionControlTick - $currentTick - 1));
                    $possessionSetupTick = max($currentTick + 1, $possessionControlTick - $setupDuration);
                }
                if ($decision['release_delay_ticks'] > 2) {
                    $actionSequence = (int) preg_replace('/\D+/', '', (string) $action['action_id']);
                    $carryTarget = [
                        'x' => Pitch::clampX($actor->x + $attackDirection * 650),
                        'y' => Pitch::clampY($actor->y + ($actionSequence % 2 === 0 ? 180 : -180)),
                    ];
                }
            }
            $goalApproachTick = null;
            if ($goalStageSchedule !== []) {
                $goalApproachTick = max($currentTick + 1, $goalStageSchedule[0]['launch_tick'] - $goalApproachDuration);
            }
            $frameStart = count($frames) - 1;
            $playFrameStart = null;

            while ($currentTick < $actionTick) {
                $currentTick++;
                $playStartTick = min(
                    $goalStageSchedule === [] ? PHP_INT_MAX : $goalStageSchedule[0]['launch_tick'],
                    $launchTick - self::PLAY_APPROACH_TICKS,
                    $setupPassTick ?? $launchTick,
                    $possessionSetupTick ?? $possessionControlTick ?? $launchTick,
                );
                $insidePlay = $currentTick >= $playStartTick;
                $attackingSide = $ball->ownerKey === null
                    ? $actionSide
                    : ($livePlayers[$ball->ownerKey]->side ?? $actionSide);
                $targetInterval = $insidePlay ? self::PLAY_TARGET_INTERVAL_TICKS : self::BACKGROUND_TARGET_INTERVAL_TICKS;
                $goalMovementStarted = $goalApproachTick !== null && $currentTick >= $goalApproachTick;
                $goalSprintStarted = $goalApproachTick !== null && $currentTick >= max($goalApproachTick, $launchTick - 80);
                if ($currentTick === 1 || $currentTick === $actionTick || $currentTick === $goalApproachTick || $currentTick % $targetInterval === 0) {
                    $this->updateTargets(
                        $livePlayers,
                        $ball,
                        $attackingSide,
                        $homeTactics,
                        $awayTactics,
                        $homeSelection['individual_tactics'] ?? [],
                        $awaySelection['individual_tactics'] ?? [],
                        $actionPhase,
                    );
                    if ($goalMovementStarted) {
                        $this->shapeGoalChance($livePlayers, $actor, $goalOrigin, $attackDirection);
                        $this->shapeGoalSequence($livePlayers, $goalSequence, $goalStageSchedule, $currentTick, $actor->side);
                    }
                }
                if ($carryTarget !== null && $currentTick >= $possessionControlTick && $currentTick < $launchTick) {
                    $actor->targetX = $carryTarget['x'];
                    $actor->targetY = $carryTarget['y'];
                }
                if ($decision !== null && $decision['action'] === OpenPlayAction::Run && $currentTick >= $launchTick) {
                    $actor->targetX = $targetX;
                    $actor->targetY = $targetY;
                }
                foreach ($livePlayers as $player) {
                    $this->movement->move(
                        $player,
                        (int) ($fitnessByKey[$player->playerKey] ?? 128),
                        sprinting: $player->playerKey === $actionPlayerKey && ($goalSprintStarted || $currentTick >= $launchTick - 20),
                        manMarking: $player->markingTargetKey !== null,
                    );
                }
                if ($setupPassTick !== null && $currentTick === $setupPassTick) {
                    $ball->launch(
                        'short-pass',
                        $ball->ownerKey ?? $actor->playerKey,
                        $actor->playerKey,
                        $actor->x,
                        $actor->y,
                        $currentTick,
                        max(1, $launchTick - $currentTick - 1),
                        0,
                    );
                }
                if ($possessionSetupTick !== null && $currentTick === $possessionSetupTick) {
                    $ball->launch(
                        'short-pass',
                        $ball->ownerKey ?? $actor->playerKey,
                        $actor->playerKey,
                        $actor->x,
                        $actor->y,
                        $currentTick,
                        max(1, $possessionControlTick - $currentTick),
                        0,
                    );
                }
                if ($possessionControlTick !== null && $currentTick === $possessionControlTick && $possessionSetupTick === null) {
                    $ball->control($actor->playerKey, $actor->x, $actor->y, $currentTick);
                    if ($carryTarget !== null) {
                        $ball->action = OpenPlayAction::Run->value;
                    }
                }
                $launchedGoalStage = array_find(
                    $goalStageSchedule,
                    fn (array $stage): bool => $stage['launch_tick'] === $currentTick,
                );
                if ($launchedGoalStage !== null) {
                    $stage = $launchedGoalStage['step'];
                    $source = $livePlayers[$stage['from_player_key']];
                    $ball->control($source->playerKey, $source->x, $source->y, $currentTick);
                    if ($stage['action'] === OpenPlayAction::Run->value) {
                        $source->targetX = $stage['target_x'];
                        $source->targetY = $stage['target_y'];
                        $ball->action = OpenPlayAction::Run->value;
                    } else {
                        $ball->launch(
                            $stage['action'],
                            $source->playerKey,
                            $stage['to_player_key'],
                            $stage['target_x'],
                            $stage['target_y'],
                            $currentTick,
                            $stage['duration'],
                            $stage['height'],
                        );
                    }
                } elseif ($goalSequence === null && $currentTick === $launchTick) {
                    if ($trajectoryAction === 'shot') {
                        $ball->control($actor->playerKey, $actor->x, $actor->y, $currentTick);
                    }
                    if ($trajectoryAction === OpenPlayAction::Run->value) {
                        $ball->control($actor->playerKey, $actor->x, $actor->y, $currentTick);
                        $ball->action = OpenPlayAction::Run->value;
                    } else {
                        $ball->launch(
                            $trajectoryAction,
                            $actor->playerKey,
                            $decision['target_player_key'] ?? null,
                            $targetX,
                            $targetY,
                            $currentTick,
                            max(1, $actionTick - $currentTick),
                            $this->trajectoryHeight((string) $action['outcome']),
                        );
                    }
                }
                $arrived = $ball->advance($currentTick);
                if ($ball->kind === 'controlled' && $ball->ownerKey !== null && isset($livePlayers[$ball->ownerKey])) {
                    $owner = $livePlayers[$ball->ownerKey];
                    $ball->x = $owner->x;
                    $ball->y = $owner->y;
                }
                $arrivedGoalStage = array_find(
                    $goalStageSchedule,
                    fn (array $stage): bool => $stage['arrival_tick'] === $currentTick,
                );
                if ($arrivedGoalStage !== null && $currentTick < $actionTick) {
                    $receiverKey = $arrivedGoalStage['step']['to_player_key'];
                    if ($receiverKey !== null && isset($livePlayers[$receiverKey])) {
                        $receiver = $livePlayers[$receiverKey];
                        $ball->control($receiverKey, $receiver->x, $receiver->y, $currentTick);
                    }
                } elseif ($arrived && $currentTick < $actionTick) {
                    if (($setupPassTick !== null || $possessionSetupTick !== null) && $currentTick < $launchTick) {
                        $ball->control($actor->playerKey, $actor->x, $actor->y, $currentTick);
                        if ($carryTarget !== null) {
                            $ball->action = OpenPlayAction::Run->value;
                        }
                    } else {
                        $ball->kind = 'loose';
                    }
                }
                $goalStageBoundary = $launchedGoalStage !== null || $arrivedGoalStage !== null;
                $capturePlayFrame = $insidePlay && ($currentTick % self::PLAY_FRAME_INTERVAL_TICKS === 0 || $currentTick === $setupPassTick || $currentTick === $possessionSetupTick || $currentTick === $possessionControlTick || $currentTick === $launchTick || $goalStageBoundary);
                if ($capturePlayFrame || $currentTick % self::FRAME_INTERVAL_TICKS === 0 || $currentTick === $actionTick) {
                    $frames[] = $this->frame($currentTick, $actionPhase, $ball, $livePlayers, $compactFrames);
                    if ($insidePlay && $playFrameStart === null) {
                        $playFrameStart = count($frames) - 1;
                    }
                }
            }

            $settlementPlayer = $this->settlementPlayer($decision, $actor, $livePlayers);
            if (($action['outcome'] ?? null) === AttemptOutcome::Saved->value
                && $finalAttempt !== null
                && $finalAttempt['to_player_key'] !== null
                && isset($livePlayers[$finalAttempt['to_player_key']])) {
                $settlementPlayer = $livePlayers[$finalAttempt['to_player_key']];
            }
            $this->settleActionBall($ball, $action, $settlementPlayer, $currentTick);
            if (($action['outcome'] ?? null) === AttemptOutcome::Saved->value) {
                $frames[array_key_last($frames)] = $this->frame($currentTick, $actionPhase, $ball, $livePlayers, $compactFrames);
            }
            $spatialAction = $action;
            $spatialAction['simulation_tick'] = $currentTick;
            $spatialAction['actor_position'] = $goalOrigin === null
                ? ['x' => Pitch::percentX($actor->x), 'y' => Pitch::percentY($actor->y)]
                : ['x' => Pitch::percentX($goalOrigin['x']), 'y' => Pitch::percentY($goalOrigin['y'])];
            $spatialAction['ball_from'] = ['x' => Pitch::percentX($ball->startX), 'y' => Pitch::percentY($ball->startY)];
            $spatialAction['ball_to'] = ['x' => Pitch::percentX($targetX), 'y' => Pitch::percentY($targetY)];
            $spatialAction['player_positions'] = $this->publicPositions($livePlayers, $playersByKey, $actionPlayerKey);
            $spatialAction['frame_start'] = $frameStart;
            $spatialAction['play_frame_start'] = $playFrameStart ?? $frameStart;
            $spatialAction['frame_end'] = count($frames) - 1;
            if ($goalSequence !== null) {
                $publicChanceSequence = array_map(
                    fn (array $step): array => [
                        'action' => $step['action'],
                        'from_player_key' => $step['from_player_key'],
                        'from_player_name' => (string) $playersByKey[$step['from_player_key']]['name'],
                        'to_player_key' => $step['to_player_key'],
                        'to_player_name' => $step['to_player_key'] === null
                            ? null
                            : (string) $playersByKey[$step['to_player_key']]['name'],
                    ],
                    $goalSequence['steps'],
                );
                $spatialAction['chance_sequence'] = $publicChanceSequence;
                if (in_array($action['outcome'], ['goal', 'own-goal'], true)) {
                    $spatialAction['goal_sequence'] = $publicChanceSequence;
                }
            }
            if (str_starts_with((string) $action['outcome'], 'penalty-kick-')) {
                // Shootouts have their own single-end choreography. The
                // compatibility engine has already placed the taker, both
                // keepers and the two centre-circle groups, so do not replace
                // those authoritative positions with open-play spatial data.
                $spatialAction['actor_position'] = $action['actor_position'];
                $spatialAction['ball_from'] = $action['ball_from'];
                $spatialAction['ball_to'] = $action['ball_to'];
                $spatialAction['player_positions'] = $action['player_positions'];
            } elseif (($action['chance_type'] ?? null) === GoalType::Penalty->value) {
                // The retro penalty cutaway uses this canonical, single-end
                // trajectory regardless of which end the open-play engine is
                // currently attacking.
                $spatialAction['actor_position'] = $action['actor_position'];
                $spatialAction['ball_from'] = $action['ball_from'];
                $spatialAction['ball_to'] = $action['ball_to'];
            }
            if ($decision !== null) {
                $spatialAction['spatial_action'] = $decision['action']->value;
                $spatialAction['secondary_player_key'] = $decision['target_player_key'];
                $spatialAction['secondary_player_name'] = $decision['target_player_key'] === null
                    ? null
                    : (string) $playersByKey[$decision['target_player_key']]['name'];
                $spatialAction['possession_result'] = $decision['retained'] ? 'retained' : 'intercepted';
                $spatialAction['opponent_player_key'] = $decision['opponent_player_key'];
                $spatialAction['tactical_context'] = [
                    'tempo' => $decision['tempo'],
                    'release_delay_ticks' => $decision['release_delay_ticks'],
                    'pressure' => $decision['pressure'],
                    'positioning' => $actorTactics['positioning'],
                    'passing' => $actorTactics['passing'],
                    'opponent_marking' => $opponentTactics['marking'],
                    'opponent_aggression' => $opponentTactics['aggression'],
                ];
            }
            $spatialTimeline[] = $spatialAction;

            if (($action['outcome'] ?? null) === 'substitution') {
                $this->applySubstitution($livePlayers, $action, $homeSelection, $awaySelection, $homeTactics, $awayTactics);
            }
            if (($action['outcome'] ?? null) === 'red-card') {
                $livePlayers[$actionPlayerKey]->dismissed = true;
                $this->marking->reconcile($livePlayers, $homeTactics, $awayTactics);
            }
            if (($action['outcome'] ?? null) === 'injury') {
                $livePlayers[$actionPlayerKey]->impairment = min(160, $livePlayers[$actionPlayerKey]->impairment + 96);
            }
        }
        unset($timeline);

        $result['engine_version'] = 'spatial_v1';
        $result['timeline'] = $spatialTimeline;
        $result['frames'] = $frames;
        $result['final_seed'] = $spatialRng->state();
        $result['goals'] = array_values(array_filter($spatialTimeline, fn (array $action): bool => in_array($action['outcome'], ['goal', 'own-goal'], true)));
        $result['cards'] = array_values(array_filter($spatialTimeline, fn (array $action): bool => in_array($action['outcome'], ['yellow-card', 'red-card'], true)));
        $result['injuries'] = array_values(array_filter($spatialTimeline, fn (array $action): bool => $action['outcome'] === 'injury'));
        $result['substitutions'] = array_values(array_filter($spatialTimeline, fn (array $action): bool => $action['outcome'] === 'substitution'));
        $eventScore = [
            'home' => count(array_filter($result['goals'], fn (array $goal): bool => $goal['side'] === 'home')),
            'away' => count(array_filter($result['goals'], fn (array $goal): bool => $goal['side'] === 'away')),
        ];
        if ($eventScore !== ['home' => $result['home_goals'], 'away' => $result['away_goals']]) {
            throw new \LogicException('Spatial score and accepted scoring events have diverged.');
        }

        return $result;
    }

    /**
     * @param  array<string, mixed>  $homeSelection
     * @param  array<string, mixed>  $awaySelection
     * @param  array<string, string>  $homeTactics
     * @param  array<string, string>  $awayTactics
     * @return array<int, SpatialPlayerState>
     */
    private function initialPlayers(array $homeSelection, array $awaySelection, array $homeTactics, array $awayTactics): array
    {
        $players = [];
        foreach ([['home', $homeSelection, $homeTactics], ['away', $awaySelection, $awayTactics]] as [$side, $selection, $tactics]) {
            $roles = FormationRoles::for((string) $selection['formation']);
            $occurrences = [];
            foreach ($selection['starting'] as $index => $playerKey) {
                $role = $roles[$index];
                $occurrence = $occurrences[$role->value] ?? 0;
                $occurrences[$role->value] = $occurrence + 1;
                $anchor = $this->formations->anchor($role, $occurrence, $side, false, $tactics);
                $players[$playerKey] = new SpatialPlayerState($playerKey, $side, $role, $anchor['x'], $anchor['y'], $anchor['x'], $anchor['y']);
            }
        }
        $this->marking->assign($players, $homeTactics, $awayTactics);

        return $players;
    }

    /**
     * @param  array<int, SpatialPlayerState>  $players
     * @param  array<string, string>  $homeTactics
     * @param  array<string, string>  $awayTactics
     * @param  array<int|string, array<string, string>>  $homeIndividualTactics
     * @param  array<int|string, array<string, string>>  $awayIndividualTactics
     */
    private function updateTargets(
        array $players,
        BallState $ball,
        string $attackingSide,
        array $homeTactics,
        array $awayTactics,
        array $homeIndividualTactics,
        array $awayIndividualTactics,
        int $phase,
    ): void {
        $distanceRanks = [];
        foreach (['home', 'away'] as $side) {
            $ranked = array_values(array_filter(
                $players,
                fn (SpatialPlayerState $player): bool => $player->active()
                    && $player->side === $side
                    && $player->assignedRole !== Position::Goalkeeper,
            ));
            usort($ranked, fn (SpatialPlayerState $left, SpatialPlayerState $right): int => [
                Pitch::distance($left->x, $left->y, $ball->x, $ball->y),
                $left->playerKey,
            ] <=> [
                Pitch::distance($right->x, $right->y, $ball->x, $ball->y),
                $right->playerKey,
            ]);
            foreach ($ranked as $rank => $rankedPlayer) {
                $distanceRanks[$rankedPlayer->playerKey] = $rank;
            }
        }
        $occurrences = ['home' => [], 'away' => []];
        foreach ($players as $player) {
            if (! $player->active()) {
                continue;
            }
            $teamTactics = $player->side === 'home' ? $homeTactics : $awayTactics;
            $individualTactics = $player->side === 'home' ? $homeIndividualTactics : $awayIndividualTactics;
            $tactics = array_merge($teamTactics, $individualTactics[$player->playerKey] ?? []);
            $occurrence = $occurrences[$player->side][$player->assignedRole->value] ?? 0;
            $occurrences[$player->side][$player->assignedRole->value] = $occurrence + 1;
            $anchor = $this->formations->anchor(
                $player->assignedRole,
                $occurrence,
                $player->side,
                $player->side === $attackingSide,
                $tactics,
                $this->endsSwapped($phase),
            );
            $rank = $distanceRanks[$player->playerKey] ?? 10;
            $ownsBall = $ball->ownerKey === $player->playerKey;
            $defendingOwnHalf = $this->isInDefendingHalf($player->side, $ball->x, $phase);
            $fullPitchPressure = ($tactics['defence'] ?? 'half-pitch') === 'full-pitch';
            $pushesForward = ($tactics['positioning'] ?? 'stay-back') === 'push-forward';
            if ($player->side !== $attackingSide) {
                $pressLinePush = $this->positioning->pressingLineAdvance(
                    $player->assignedRole,
                    $fullPitchPressure,
                    $pushesForward,
                );
                $anchor['x'] = Pitch::clampX($anchor['x'] + $this->attackDirection($player->side, $phase) * $pressLinePush);
            }
            $attraction = $this->positioning->ballAttraction(
                $player->assignedRole,
                $rank,
                $ownsBall,
                $player->side === $attackingSide,
                $fullPitchPressure,
                $defendingOwnHalf,
                $pushesForward,
            );
            $player->targetX = Pitch::clampX(intdiv($anchor['x'] * (100 - $attraction) + $ball->x * $attraction, 100));
            $player->targetY = Pitch::clampY(intdiv($anchor['y'] * (100 - $attraction) + $ball->y * $attraction, 100));
            if ($player->side !== $attackingSide
                && ($tactics['offside'] ?? 'play-safe') === 'offside-trap'
                && in_array($player->assignedRole, [Position::LeftBack, Position::CentreBack, Position::RightBack], true)) {
                $direction = $this->attackDirection($player->side, $phase);
                $player->targetX = Pitch::clampX($player->targetX + $direction * 350);
            }
        }
        $this->alignDefensiveLines($players, $homeTactics, $awayTactics);
        $this->applyManMarkingTargets($players, $attackingSide, $phase);
        $this->keepAttackingLineOnside($players, $ball, $attackingSide, $phase);
    }

    /** @param array<int, SpatialPlayerState> $players */
    private function applyManMarkingTargets(array $players, string $attackingSide, int $phase): void
    {
        foreach ($players as $player) {
            if (! $player->active()
                || $player->side === $attackingSide
                || $player->markingTargetKey === null) {
                continue;
            }
            $target = $players[$player->markingTargetKey] ?? null;
            if ($target === null || ! $target->active()) {
                continue;
            }
            $markingPosition = $this->positioning->manMarkingPosition(
                $player->targetX,
                $player->targetY,
                $target->x,
                $target->y,
                $player->assignedRole,
                $this->attackDirection($player->side, $phase),
            );
            $player->targetX = $markingPosition['x'];
            $player->targetY = $markingPosition['y'];
        }
    }

    /**
     * @param  array<int, SpatialPlayerState>  $players
     * @param  array<string, string>  $homeTactics
     * @param  array<string, string>  $awayTactics
     */
    private function alignDefensiveLines(array $players, array $homeTactics, array $awayTactics): void
    {
        foreach (['home' => $homeTactics, 'away' => $awayTactics] as $side => $tactics) {
            $defenders = array_values(array_filter(
                $players,
                fn (SpatialPlayerState $player): bool => $player->active()
                    && $player->side === $side
                    && in_array($player->assignedRole, [Position::LeftBack, Position::CentreBack, Position::RightBack], true),
            ));
            if (count($defenders) < 2) {
                continue;
            }
            $lineX = $this->positioning->defensiveLine(array_column($defenders, 'targetX'));
            $offsideTrap = ($tactics['offside'] ?? 'play-safe') === 'offside-trap';
            foreach ($defenders as $defender) {
                $defender->targetX = Pitch::clampX($this->positioning->alignWithDefensiveLine(
                    $defender->targetX,
                    $lineX,
                    $offsideTrap,
                ));
            }
        }
    }

    /** @param array<int, SpatialPlayerState> $players */
    private function keepAttackingLineOnside(array $players, BallState $ball, string $attackingSide, int $phase): void
    {
        $opponentTargets = array_values(array_map(
            fn (SpatialPlayerState $player): int => $player->targetX,
            array_filter(
                $players,
                fn (SpatialPlayerState $player): bool => $player->active() && $player->side !== $attackingSide,
            ),
        ));
        $forwardRoles = [
            Position::AttackingMidfield,
            Position::LeftWing,
            Position::RightWing,
            Position::CentreForward,
            Position::Striker,
        ];
        $attackDirection = $this->attackDirection($attackingSide, $phase);
        foreach ($players as $player) {
            if (! $player->active()
                || $player->side !== $attackingSide
                || ! in_array($player->assignedRole, $forwardRoles, true)) {
                continue;
            }
            $player->targetX = Pitch::clampX($this->positioning->keepOnside(
                $player->targetX,
                $ball->x,
                $opponentTargets,
                $attackDirection,
            ));
        }
    }

    /**
     * @param  array<int, SpatialPlayerState>  $players
     * @param  array{x: int, y: int, inside_box: bool}  $origin
     */
    private function shapeGoalChance(array $players, SpatialPlayerState $actor, array $origin, int $attackDirection): void
    {
        $actor->targetX = $origin['x'];
        $actor->targetY = $origin['y'];

        $support = array_values(array_filter(
            $players,
            fn (SpatialPlayerState $player): bool => $player->active()
                && $player->side === $actor->side
                && $player->playerKey !== $actor->playerKey
                && $player->assignedRole !== Position::Goalkeeper,
        ));
        usort($support, fn (SpatialPlayerState $left, SpatialPlayerState $right): int => [
            Pitch::distance($left->x, $left->y, $origin['x'], $origin['y']),
            $left->playerKey,
        ] <=> [
            Pitch::distance($right->x, $right->y, $origin['x'], $origin['y']),
            $right->playerKey,
        ]);
        $supportOffsets = [
            ['x' => -550, 'y' => -850],
            ['x' => -900, 'y' => 850],
            ['x' => -1450, 'y' => 0],
        ];
        foreach (array_slice($support, 0, count($supportOffsets)) as $index => $player) {
            $player->targetX = Pitch::clampX($origin['x'] + $supportOffsets[$index]['x'] * $attackDirection);
            $player->targetY = Pitch::clampY($origin['y'] + $supportOffsets[$index]['y']);
        }

        $defenders = array_values(array_filter(
            $players,
            fn (SpatialPlayerState $player): bool => $player->active()
                && $player->side !== $actor->side
                && $player->assignedRole !== Position::Goalkeeper,
        ));
        usort($defenders, fn (SpatialPlayerState $left, SpatialPlayerState $right): int => [
            Pitch::distance($left->x, $left->y, $origin['x'], $origin['y']),
            $left->playerKey,
        ] <=> [
            Pitch::distance($right->x, $right->y, $origin['x'], $origin['y']),
            $right->playerKey,
        ]);
        $defensiveOffsets = [
            ['x' => 250, 'y' => -420],
            ['x' => 420, 'y' => 420],
            ['x' => 720, 'y' => -1050],
            ['x' => 850, 'y' => 1050],
        ];
        foreach (array_slice($defenders, 0, count($defensiveOffsets)) as $index => $player) {
            $player->targetX = Pitch::clampX($origin['x'] + $defensiveOffsets[$index]['x'] * $attackDirection);
            $player->targetY = Pitch::clampY($origin['y'] + $defensiveOffsets[$index]['y']);
        }
    }

    /**
     * @param  array{steps: list<array{action: string, from_player_key: int, to_player_key: int|null, target_x: int, target_y: int, duration: int, height: int}>}  $sequence
     * @return list<array{step: array{action: string, from_player_key: int, to_player_key: int|null, target_x: int, target_y: int, duration: int, height: int}, launch_tick: int, arrival_tick: int}>
     */
    private function goalStageSchedule(array $sequence, int $actionTick): array
    {
        $gapDuration = max(0, count($sequence['steps']) - 1) * 2;
        $cursor = $actionTick - array_sum(array_column($sequence['steps'], 'duration')) - $gapDuration;
        $schedule = [];
        foreach ($sequence['steps'] as $step) {
            $arrivalTick = $cursor + $step['duration'];
            $schedule[] = [
                'step' => $step,
                'launch_tick' => $cursor,
                'arrival_tick' => $arrivalTick,
            ];
            $cursor = $arrivalTick + 2;
        }

        return $schedule;
    }

    /**
     * @param  array<int, SpatialPlayerState>  $players
     * @param  array{positions: array<int, array{x: int, y: int}>, wall: array{x: int, y: int}|null}  $sequence
     * @param  list<array{step: array{action: string, from_player_key: int, to_player_key: int|null, target_x: int, target_y: int, duration: int, height: int}, launch_tick: int, arrival_tick: int}>  $schedule
     */
    private function shapeGoalSequence(
        array $players,
        array $sequence,
        array $schedule,
        int $currentTick,
        string $attackingSide,
    ): void {
        foreach ($sequence['positions'] as $playerKey => $position) {
            if (! isset($players[$playerKey]) || ! $players[$playerKey]->active()) {
                continue;
            }
            $players[$playerKey]->targetX = $position['x'];
            $players[$playerKey]->targetY = $position['y'];
        }
        foreach ($schedule as $stage) {
            $step = $stage['step'];
            if ($step['action'] !== OpenPlayAction::Run->value
                || $currentTick < $stage['launch_tick']) {
                continue;
            }
            if (isset($players[$step['from_player_key']])) {
                $players[$step['from_player_key']]->targetX = $step['target_x'];
                $players[$step['from_player_key']]->targetY = $step['target_y'];
            }
        }
        if ($sequence['wall'] === null) {
            return;
        }
        $wall = $sequence['wall'];
        $defenders = array_values(array_filter(
            $players,
            fn (SpatialPlayerState $player): bool => $player->active()
                && $player->side !== $attackingSide
                && $player->assignedRole !== Position::Goalkeeper,
        ));
        usort($defenders, fn (SpatialPlayerState $left, SpatialPlayerState $right): int => [
            Pitch::distance($left->x, $left->y, $wall['x'], $wall['y']),
            $left->playerKey,
        ] <=> [
            Pitch::distance($right->x, $right->y, $wall['x'], $wall['y']),
            $right->playerKey,
        ]);
        foreach (array_slice($defenders, 0, 4) as $index => $defender) {
            $defender->targetX = $wall['x'];
            $defender->targetY = Pitch::clampY($wall['y'] + [-225, -75, 75, 225][$index]);
        }
    }

    /** @param array<string, mixed> $action */
    private function actionTick(array $action, int $currentTick): int
    {
        $periodOffsetMinutes = ((int) $action['phase']) > 6 ? 0 : 0;
        $target = (((int) $action['minute']) + $periodOffsetMinutes) * 60 * self::TICKS_PER_MATCH_SECOND;

        return max($currentTick + 10, $target);
    }

    /** @param array<int, SpatialPlayerState> $players */
    private function nearestPlayer(array $players, int $x, int $y, string $side): SpatialPlayerState
    {
        $eligible = array_values(array_filter($players, fn (SpatialPlayerState $player): bool => $player->side === $side && $player->active()));
        usort($eligible, fn (SpatialPlayerState $left, SpatialPlayerState $right): int => [Pitch::distance($left->x, $left->y, $x, $y), $left->playerKey] <=> [Pitch::distance($right->x, $right->y, $x, $y), $right->playerKey]);

        return $eligible[0];
    }

    /**
     * @param  null|array<string, mixed>  $decision
     * @param  array<int, SpatialPlayerState>  $players
     */
    private function settlementPlayer(?array $decision, SpatialPlayerState $actor, array $players): SpatialPlayerState
    {
        if ($decision === null) {
            return $actor;
        }
        $playerKey = $decision['retained']
            ? $decision['target_player_key']
            : $decision['opponent_player_key'];

        return is_int($playerKey) && isset($players[$playerKey]) ? $players[$playerKey] : $actor;
    }

    /**
     * @param  array<int, SpatialPlayerState>  $players
     * @param  array<int, array<string, mixed>>  $persistentPlayers
     * @return list<array<string, mixed>>
     */
    private function publicPositions(array $players, array $persistentPlayers, int $activePlayerKey): array
    {
        return array_values(array_map(fn (SpatialPlayerState $player): array => [
            'player_key' => $player->playerKey,
            'player_name' => (string) ($persistentPlayers[$player->playerKey]['name'] ?? ''),
            'assigned_role' => $this->roleAbbreviation($player->assignedRole),
            'side' => $player->side,
            'x' => Pitch::percentX($player->x),
            'y' => Pitch::percentY($player->y),
            'active' => $player->playerKey === $activePlayerKey,
            'energy' => $player->energy,
            'state' => $player->state,
        ], array_filter($players, fn (SpatialPlayerState $player): bool => $player->active())));
    }

    /**
     * @param  array<int, SpatialPlayerState>  $players
     * @return array<string, mixed>
     */
    private function frame(int $tick, int $phase, BallState $ball, array $players, bool $compactPlayers = false): array
    {
        $frame = [
            'tick' => $tick,
            'match_second' => intdiv($tick, self::TICKS_PER_MATCH_SECOND),
            'phase' => $phase,
            'ball' => [
                'x' => Pitch::percentX($ball->x),
                'y' => Pitch::percentY($ball->y),
                'z' => $ball->z,
                'state' => $ball->kind,
                'action' => $ball->action,
                'start_x' => Pitch::percentX($ball->startX),
                'start_y' => Pitch::percentY($ball->startY),
                'controlling_player_key' => $ball->ownerKey,
            ],
            'players' => $compactPlayers
                ? $this->packedFramePlayers($players)
                : array_values(array_map(fn (SpatialPlayerState $player): array => [
                    'player_key' => $player->playerKey,
                    'x' => Pitch::percentX($player->x),
                    'y' => Pitch::percentY($player->y),
                    'facing' => $this->attackDirection($player->side, $phase) === 1 ? 0 : 180,
                    'state' => $player->state,
                    'energy' => $player->energy,
                    'assigned_role' => $this->roleAbbreviation($player->assignedRole),
                ], array_filter($players, fn (SpatialPlayerState $player): bool => $player->active()))),
        ];
        if ($compactPlayers) {
            $frame['players_packed'] = true;
        }

        return $frame;
    }

    /**
     * @param  array<int, SpatialPlayerState>  $players
     * @return list<int>
     */
    private function packedFramePlayers(array $players): array
    {
        $packed = [];
        foreach ($players as $player) {
            if (! $player->active()) {
                continue;
            }
            array_push(
                $packed,
                $player->playerKey,
                Pitch::percentX($player->x),
                Pitch::percentY($player->y),
                $player->state,
                $player->energy,
            );
        }

        return $packed;
    }

    /** @param array<string, mixed> $action */
    private function settleActionBall(BallState $ball, array $action, SpatialPlayerState $actor, int $tick): void
    {
        $outcome = (string) $action['outcome'];
        if (in_array($outcome, ['goal', 'own-goal', 'wide', 'over', 'post', 'crossbar', 'corner', 'offside', 'foul', 'yellow-card', 'red-card', 'stoppage'], true)) {
            $ball->kind = 'dead';
            $ball->ownerKey = null;
            $ball->z = 0;

            return;
        }
        $ball->control($actor->playerKey, $ball->x, $ball->y, $tick);
    }

    /** @param array<int, SpatialPlayerState> $players */
    private function swapEnds(array $players, BallState $ball): void
    {
        foreach ($players as $player) {
            $player->x = Pitch::LENGTH_CM - $player->x;
            $player->targetX = Pitch::LENGTH_CM - $player->targetX;
        }
        $ball->x = Pitch::LENGTH_CM - $ball->x;
        $ball->startX = Pitch::LENGTH_CM - $ball->startX;
        $ball->targetX = Pitch::LENGTH_CM - $ball->targetX;
    }

    /**
     * @param  array<int, SpatialPlayerState>  $players
     * @param  array<string, mixed>  $action
     * @param  array<string, mixed>  $homeSelection
     * @param  array<string, mixed>  $awaySelection
     * @param  array<string, string>  $homeTactics
     * @param  array<string, string>  $awayTactics
     */
    private function applySubstitution(array &$players, array $action, array $homeSelection, array $awaySelection, array $homeTactics, array $awayTactics): void
    {
        $incomingKey = (int) $action['player_key'];
        $outgoingKey = (int) ($action['replaced_player_key'] ?? -1);
        if (isset($players[$incomingKey]) || ! isset($players[$outgoingKey])) {
            return;
        }
        $outgoing = $players[$outgoingKey];
        unset($players[$outgoingKey]);
        $players[$incomingKey] = new SpatialPlayerState(
            $incomingKey,
            $outgoing->side,
            $outgoing->assignedRole,
            $outgoing->x,
            $outgoing->y,
            $outgoing->targetX,
            $outgoing->targetY,
            markingTargetKey: $outgoing->markingTargetKey,
        );
        $this->marking->reconcile($players, $homeTactics, $awayTactics);
    }

    /** @param array<string, string> $tactics */
    private function trajectoryDuration(int $fromX, int $fromY, int $toX, int $toY, ?OpenPlayAction $action = null, array $tactics = []): int
    {
        $centimetresPerTick = match ($action) {
            OpenPlayAction::LongPass, OpenPlayAction::HighBall, OpenPlayAction::Clearance => 250,
            OpenPlayAction::Cross, OpenPlayAction::Attempt => 230,
            OpenPlayAction::Run => 120,
            default => 180,
        };
        if (($tactics['possession'] ?? 'keep-ball') === 'pass-quickly' && $action !== OpenPlayAction::Run) {
            $centimetresPerTick += 35;
        }

        return max(8, min(50, intdiv(Pitch::distance($fromX, $fromY, $toX, $toY), $centimetresPerTick)));
    }

    private function isInDefendingHalf(string $side, int $ballX, int $phase): bool
    {
        $defendsLeft = $this->attackDirection($side, $phase) === 1;

        return $defendsLeft ? $ballX <= intdiv(Pitch::LENGTH_CM, 2) : $ballX >= intdiv(Pitch::LENGTH_CM, 2);
    }

    /**
     * @param  list<array<string, mixed>>  $timeline
     * @param  array<string, mixed>  $homeSelection
     * @param  array<string, mixed>  $awaySelection
     * @param  array<string, mixed>  $world
     * @return list<array<string, mixed>>
     */
    private function plannedSubstitutionTimeline(array $timeline, array $homeSelection, array $awaySelection, array $world): array
    {
        $players = array_column($world['players'], null, 'player_key');
        foreach (['home' => $homeSelection, 'away' => $awaySelection] as $side => $selection) {
            $plans = $selection['planned_substitutions'] ?? [];
            if (! is_array($plans) || $plans === []) {
                continue;
            }
            if (count($plans) > 3) {
                throw new \DomainException('A team may make no more than three substitutions in a match.');
            }
            $active = $selection['starting'];
            $bench = $selection['bench'];
            $templateIndex = array_find_key($timeline, fn (array $action): bool => $action['side'] === $side && $action['outcome'] === 'substitution');
            if (! is_int($templateIndex)) {
                continue;
            }
            foreach ($plans as $planIndex => $plan) {
                if (! is_array($plan)) {
                    continue;
                }
                $outgoing = (int) $plan['outgoing_player_key'];
                $incoming = (int) $plan['incoming_player_key'];
                if (! in_array($outgoing, $active, true) || ! in_array($incoming, $bench, true) || in_array($incoming, $active, true)) {
                    throw new \DomainException('A planned substitution must replace an active player with an unused bench player.');
                }
                if ($planIndex === 0) {
                    $eventIndex = $templateIndex;
                } else {
                    $timeline[] = $timeline[$templateIndex];
                    $eventIndex = array_key_last($timeline);
                }
                $timeline[$eventIndex]['player_key'] = $incoming;
                $timeline[$eventIndex]['primary_player_id'] = $incoming;
                $timeline[$eventIndex]['player_name'] = (string) $players[$incoming]['name'];
                $timeline[$eventIndex]['replaced_player_key'] = $outgoing;
                $timeline[$eventIndex]['replaced_player_name'] = (string) $players[$outgoing]['name'];
                $timeline[$eventIndex]['minute'] = (int) $plan['earliest_minute'];
                $timeline[$eventIndex]['phase'] = min(8, max(1, intdiv(max(1, (int) $plan['earliest_minute']) - 1, 15) + 1));
                $timeline[$eventIndex]['planned'] = true;
                $active = array_values(array_map(fn (int $key): int => $key === $outgoing ? $incoming : $key, $active));
                $bench = array_values(array_diff($bench, [$incoming]));
            }
        }

        usort($timeline, fn (array $left, array $right): int => [$left['minute'], $left['simulation_tick']] <=> [$right['minute'], $right['simulation_tick']]);
        $previous = null;
        foreach ($timeline as $index => &$action) {
            $action['action_id'] = sprintf('A%03d', $index + 1);
            $action['previous_action_id'] = $previous;
            $previous = $action['action_id'];
        }
        unset($action);

        return $timeline;
    }

    private function trajectoryAction(string $outcome): string
    {
        return match ($outcome) {
            'goal', 'save', 'wide', 'over', 'post', 'crossbar', 'blocked', 'deflected', 'own-goal' => 'shot',
            'corner' => 'cross',
            'free-kick' => 'free-kick',
            default => 'short-pass',
        };
    }

    private function trajectoryHeight(string $outcome): int
    {
        return in_array($outcome, ['corner', 'crossbar', 'over', 'clearance'], true) ? 220 : 0;
    }

    private function toCentimetresX(int $percent): int
    {
        return Pitch::clampX((int) round($percent * Pitch::LENGTH_CM / 100));
    }

    /** @param array<string, mixed> $action */
    private function actionTargetX(array $action): int
    {
        $outcome = (string) $action['outcome'];
        if (in_array($outcome, ['goal', 'own-goal', 'save', 'wide', 'over', 'post', 'crossbar', 'blocked', 'deflected', 'penalty-kick-scored', 'penalty-kick-missed'], true)) {
            return $this->attackDirection((string) $action['side'], (int) $action['phase']) === 1
                ? Pitch::LENGTH_CM
                : 0;
        }

        return $this->toCentimetresX((int) $action['ball_to']['x']);
    }

    private function attackDirection(string $side, int $phase): int
    {
        $startsPositive = $side === 'home';

        return $startsPositive !== $this->endsSwapped($phase) ? 1 : -1;
    }

    private function endsSwapped(int $phase): bool
    {
        return in_array($phase, [4, 5, 6, 8], true);
    }

    private function toCentimetresY(int $percent): int
    {
        return Pitch::clampY((int) round($percent * Pitch::WIDTH_CM / 100));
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
}
