import type { OfferReviewStatus, OfferReview } from "../platform/nativeOfferReview";
import { useEffect, useLayoutEffect, useMemo, useRef, useState } from "react";
import type {
  CSSProperties,
  FormEvent,
  KeyboardEvent,
  PointerEvent as ReactPointerEvent,
  ReactNode,
} from "react";
import "./PlayerGame.css";
import { createReadOnlyPlayerGame, disconnectedPlayerGame, type PlayerGamePlatform } from "../platform/playerGamePlatform";
import type { DecisionStatus, ClubDecision, ClubDecisionInput } from "../platform/nativeClubDecisions";
import { weeklyFinanceReport as mapWeeklyFinanceReport, type WeeklyStatus } from "../platform/nativeWeeklyAccounts";
import type { NativeMatchStatus, CompactMatchSummary, FirstFriendlySelection } from "../platform/nativeFirstFriendly";
import { coherentCareerRead, scopedGameStorage, type CareerLoadStatus } from "../platform/nativeCareerLoad";
import { ApiRequestError, writeOutcomeIsUncertain } from "./apiRequestError";
import { shortlistBudgetAfter, type ShortlistCosts } from "./transferShortlist";
import {
  buildRecoveryPlans,
  recoveryPlanDraft,
  type RecoveryPlan,
} from "./recoveryBriefing";
import MatchViewer from "./MatchViewer";
import type {
  LiveManagementCommand,
  LiveManagementUpdate,
} from "./MatchViewer";
import { matchStatisticRows, type MatchStatistics } from "./matchStatistics";
import MatchReportBoundary from "./MatchReportBoundary";
import type { MatchAction } from "./matchPlayback";
import {
  isMatchReportForClub,
  isPlayableMatchReport,
  matchRecoveryState,
} from "./matchReportRecovery";
import { formationSlots } from "./formationLayout";
import {
  positionSuitability,
  positionSuitabilityLabel,
} from "./positionSuitability";
import {
  starterPlacementIssue,
  assignPlayerToBenchSlot,
  assignPlayerToSlot,
  autoSelectBench,
  autoSelectLineup,
  autoSelectionReasons,
  benchAfterStarterAssignment,
  lineupIssues,
  clearPlayerFromLineupSlot,
  orderSelectionPlayers,
  playersInFormationOrder,
  reconcileSavedLineup,
} from "./lineupSelection";
import {
  continueLabel,
  nextCareerStep,
  type ContinueStep,
} from "./careerContinue";
import {
  currentTablePosition,
  defaultDivisionIndex,
  type CurrentTablePosition,
} from "./competitionStandings";
import { filledSkillSegments } from "./qualitativeSkills";
import {
  buildNewspaperStory,
  matchCoveragePerspective,
  recentClubResults,
  reconcileTitleRaceContext,
} from "./newspaper";
import {
  fixturesForClubSchedule,
  matchStageLabel,
  nextClubFixture,
} from "./fixtureSchedule";
import {
  aggregateForTie,
  buildCompetitionRoundSections,
  buildCompetitionTies,
  type CompetitionTie,
} from "./competitionResults";
import {
  buildMatchPreview,
  fractionalOdds,
  matchPreviewPerspective,
} from "./matchPreview";
import {
  buildAssistantSquadReport,
  isAssistantSquadReport,
  type AssistantSquadReport as AssistantSquadReportData,
} from "./assistantReport";
import {
  assessSquadNeeds,
  playersForUnit,
  type SquadNeed,
} from "./squadAdvice";
import {
  adjustBidMillions,
  bidRejectionMessage,
  bidSliderMaximum,
  bidShouldOpenNegotiations,
  canBidForPlayer,
  clampBidMillions,
  initialBidMillions,
} from "./transferBid";
import {
  displayedPlayerValuation,
  listedAgeBands,
  listedPlayerTypes,
  listedPriceBands,
  listedPositions,
  matchesListedMarketFilters,
  matchesListedPlayerFilters,
  matchesSquadFilter,
  orderSquad,
  positionShorthand,
  squadFilters,
  type ListedAgeBand,
  type ListedPriceBand,
} from "./squadPresentation";
import {
  assistantFitnessAdvice,
  fitnessLevel,
  fitnessRisk,
} from "./playerFitness";
import { assistantConfidenceAdvice, confidenceLevel } from "./playerConfidence";
import { manualSections } from "./manualContent";
import { savedPlaybackMode } from "./playbackPreference";
import {
  careerHeaderClock,
  careerPeriodLabel,
  lastSavedLabel,
} from "./careerPresentation";
import { buildSeasonLaunchStory } from "./seasonLaunch";
import {
  publicationClass,
  publicationForKey,
  publicationStrapline,
} from "./newspaperBrand";
import {
  completedSeasonEntries,
  matchCompletedSeason,
  matchNeedsEuropeanRoundup,
} from "./seasonTransition";
import { cupSeasonLabel, type CupSeasonPerformance } from "./seasonHistory";
import {
  fixtureCompetitionClass,
  fixtureResult,
  fixtureVenue,
} from "./fixturePresentation";
import {
  type ClubDivisionLookup,
  divisionColourClass,
} from "./divisionPresentation";
import {
  calculateDivisionStatistics,
  completedLeagueGamesForClub,
  type DivisionRecord,
} from "./divisionStatistics";
import { boardSupportLabel } from "./boardConfidence";
import { managerChangedClub } from "./careerClubChange";
import { clubsGroupedByCountry } from "./clubDirectory";
import {
  matchesScoutingFilters,
  scoutingAgeBands,
  type ScoutingAgeBand,
  type ScoutingOrigin,
} from "./scoutingFilters";
import { paginateMarketResults } from "./marketPagination";
import {
  clubLedgerCategoryLabel,
  wageRoomAfterRenewal,
} from "./financePresentation";
import {
  defaultTeamTactics,
  tacticLabel,
  tacticOptions,
  type TeamTactics,
} from "./teamTactics";
import {
  locksCareerNavigationDuringPostMatch,
  postMatchAutoContinueSeconds,
  postMatchCountdownRemaining,
  type MatchDayStage,
} from "./guidedPostMatchFlow";

type SkillProfile = Record<string, string>;
type IndividualTactics = Record<number, Partial<TeamTactics>>;
type TransferHistoryEntry = {
  player_key: number;
  player_name: string;
  from_club: string;
  to_club: string;
  amount_minor_units: number;
  season: number;
  week: number;
  tick: number;
  forced?: boolean;
};
type ComputerTransfer = {
  player_name: string;
  position: string;
  from_club: string;
  to_club: string;
};
type PlayerHistoryEntry = {
  season: number;
  club: string;
  appearances: number;
  substitute_appearances: number;
  goals: number;
  average_rating_tenths: number | null;
};
type SeasonSquadPlayer = Pick<Player, "name" | "position" | "age" | "skill"> & {
  stats?: [
    appearances: number,
    substituteAppearances: number,
    goals: number,
    assists: number,
    averageRatingTenths: number | null,
  ];
};

type ManagerSeason = {
  season: number;
  club_name: string;
  division: string;
  position: number;
  points?: number;
  champion?: boolean;
  promoted?: boolean;
  relegated?: boolean;
  honours?: string[];
  fa_cup?: CupSeasonPerformance;
  league_cup?: CupSeasonPerformance;
  reputation_change?: number;
  board_objectives?: { label: string; status: string }[];
  squad_snapshot?: SeasonSquadPlayer[];
  squad_statistics_recorded?: boolean;
};

type Career = {
  id: number;
  name: string;
  club_name: string;
  season: number;
  game_week: number;
  version: number;
  last_saved_at: string | null;
  recovery_status: string;
  manual_saves: { name: string; saved_at: string | null }[];
};
type Credits = { balance: number; unlimited: boolean };
type CareerSetupClub = { name: string; reputation: string };
type CareerSetup = {
  countries: { code: string; name: string; playable: boolean }[];
  leagues: { name: string; country: string; clubs: CareerSetupClub[] }[];
};
type Player = {
  selection_key: number;
  name: string;
  position: string;
  proficiency: string;
  preferred_foot: string;
  age: number;
  country: string;
  valuation_minor_units: number;
  skill: string;
  skills: SkillProfile;
  scout_report: ScoutReport;
  condition: string;
  form: string;
  confidence: string;
  availability: string;
  squad_status: "main" | "reserve";
  suspension_matches: number;
  international_call_up: boolean;
  role: string;
  contract: string;
  transfer_history?: TransferHistoryEntry[] | null;
  player_history?: PlayerHistoryEntry[] | null;
  statistics: {
    appearances?: number;
    substitute_appearances?: number;
    goals?: number;
    goals_conceded?: number;
    assists?: number;
    yellow_cards?: number;
    red_cards?: number;
    average_rating_tenths?: number;
    recent_performance_ratings?: {
      fixture_index: number;
      rating_tenths: number;
    }[];
  };
};
type Fixture = {
  fixture_index: number;
  competition: string;
  round: number;
  date: string;
  home_club: string;
  away_club: string;
  home_goals: number | null;
  away_goals: number | null;
  playable: boolean;
  watchable_final?: boolean;
  leg?: number;
  home_strength?: number;
  away_strength?: number;
};
type CompetitionDetail = {
  name: string;
  stage: string;
  winner: string | null;
  fixtures: {
    fixture_index: number;
    round: number;
    date: string;
    home_club: string;
    away_club: string;
    home_goals: number | null;
    away_goals: number | null;
    leg?: number | null;
    group?: string | null;
    group_matchday?: number | null;
    aggregate_home?: number | null;
    aggregate_away?: number | null;
    resolved_by?: "aggregate" | "away-goals" | "penalties" | null;
  }[];
  slots: {
    round: number;
    date: string;
    stage?: string;
    leg?: number | null;
  }[];
  groups: {
    name: string;
    table: {
      club_name: string;
      played: number;
      won: number;
      drawn: number;
      lost: number;
      goals_for: number;
      goals_against: number;
      points: number;
    }[];
  }[];
};
type Football = {
  club: {
    name: string;
    division: string;
    reputation: string;
    stadium_capacity: number;
    default_formation?: string;
    default_tactics?: TeamTactics;
  };
  squad: {
    club_name: string;
    main_squad_limit: number;
    overall_squad_limit: number;
    main_squad_count: number;
    reserve_squad_count: number;
    players: Player[];
  };
  divisions: {
    name: string;
    table: {
      club_name: string;
      played: number;
      won: number;
      drawn: number;
      lost: number;
      goals_for: number;
      goals_against: number;
      points: number;
      records: {
        league_wins: number;
        fa_cup_wins: number;
        league_cup_wins: number;
        longest_winning_run: number;
        longest_unbeaten_run: number;
        longest_winless_run: number;
        longest_losing_run: number;
        most_goals_scored: number;
        most_goals_conceded: number;
        season_history: ClubSeasonHistory[];
      };
    }[];
  }[];
  fixtures: Fixture[];
  calendar: {
    calendar: {
      season: number;
      week: number;
      stage: string;
      friendly_opponents: string[];
    };
    competitions: string[];
    cups: {
      name: string;
      winner: string | null;
      rounds: {
        round: number;
        label?: string;
        date: string;
        ties: number;
        clubs: string[];
      }[];
    }[];
    competition_details: CompetitionDetail[];
  };
};
type MatchReport = {
  fixture_index?: number;
  fixture_date?: string;
  home_club: string;
  away_club: string;
  home_goals: number;
  away_goals: number;
  shock_result?: boolean;
  home_team_strength?: number;
  away_team_strength?: number;
  playback_mode: string;
  formations?: { home: string; away: string };
  tactics?: { home: TeamTactics; away: TeamTactics };
  competition: string;
  competition_round: number;
  competition_leg?: number | null;
  aggregate?: { team_a: number; team_b: number } | null;
  aggregate_context?: {
    first_leg_home: number;
    first_leg_away: number;
  } | null;
  tie_resolved_by?: "aggregate" | "away-goals" | "penalties" | null;
  cup_final?: boolean;
  cup_winner?: string | null;
  neutral_final?: boolean;
  cup_progression?: "advanced" | "eliminated" | null;
  season_advanced?: boolean;
  season_completed?: boolean;
  season_finance?: {
    opening_balance: number;
    closing_balance: number;
    market_tick: number;
    entries: Economy["finance"]["ledger"];
    transfer_budget_minor_units: number;
    available_transfer_funds_minor_units?: number;
    wage_budget_minor_units: number;
    weekly_payroll_minor_units: number;
    wage_variance_minor_units: number;
    chairman_warning: string | null;
    computer_transfers: ComputerTransfer[];
  } | null;
  season_review?: {
    season: number;
    next_season: number;
    club_name: string;
    division: string;
    position: number;
    points?: number;
    champion?: boolean;
    promoted?: boolean;
    relegated?: boolean;
    honours?: string[];
    fa_cup?: CupSeasonPerformance;
    league_cup?: CupSeasonPerformance;
    board_objectives?: { label: string; status: string }[];
    club_reputation_change?: { from: string; to: string };
    job_changes?: { club_name: string; departure: string | null }[];
    squad_snapshot?: SeasonSquadPlayer[];
    movements?: {
      division: string;
      promoted: { club_name: string; destination: string }[];
      relegated: { club_name: string; destination: string }[];
    }[];
    transfer_budget_minor_units: number;
    wage_budget_minor_units: number;
  } | null;
  final_league_game?: boolean;
  final_league_position?: number | null;
  expected_league_position?: number | null;
  division_size?: number | null;
  relegation_places?: number | null;
  extra_time?: boolean;
  penalties?: { home: number; away: number; winner: string } | null;
  resolution?: {
    mode: "knockout" | "draw_allowed";
    extra_time_on_draw: boolean;
    penalties_after_extra_time: boolean;
    extra_time_played: boolean;
    decided_by_penalties: boolean;
  };
  match_week?: number;
  next_week?: number;
  board_review?: {
    stage: "scheduled" | "backed" | "deferred" | "cleared";
    season: number;
    week: number;
    detail: string;
  } | null;
  manager_news?: {
    type: "dismissal" | "appointment";
    headline: string;
    detail: string;
    club_name: string;
    manager_name: string;
    board_quote?: string;
    fan_quote?: string;
    replacement_manager?: string;
    player_manager?: boolean;
  }[];
  season_narrative?: {
    season: number;
    tick: number;
    competition: string;
    result: "win" | "draw" | "loss";
    opponent: string;
    context: import("./newspaper").SeasonNarrativeContext;
    chairman_statement: string;
    dressing_room_reaction: string;
  } | null;
  man_of_the_match: {
    player_name: string;
    club_name?: string;
    rating_tenths: number;
  };
  ratings: {
    player_name: string;
    club_name?: string;
    rating_tenths: number;
  }[];
  lineups: {
    home: {
      name: string;
      position: string;
      age: number;
      assigned_role?: string;
      suitability?: string;
      rating: string;
    }[];
    away: {
      name: string;
      position: string;
      age: number;
      assigned_role?: string;
      suitability?: string;
      rating: string;
    }[];
  };
  timeline: MatchAction[];
  statistics: MatchStatistics;
};
type MatchDebriefReport = Pick<
  MatchReport,
  | "home_club"
  | "away_club"
  | "home_goals"
  | "away_goals"
  | "statistics"
  | "lineups"
  | "ratings"
  | "man_of_the_match"
  | "aggregate_context"
  | "resolution"
  | "penalties"
>;
type SavedAssistantReport = AssistantSquadReportData & {
  match?: MatchDebriefReport;
};

type SigningEligibility = {
  eligible: boolean;
  reason: string | null;
  reputation_concern: boolean;
};
type EconomyPlayer = {
  signing_eligibility?: SigningEligibility;
  selection_key: number;
  name: string;
  position: string;
  age: number;
  retiring_this_season?: boolean;
  country: string;
  skill: string;
  skills: SkillProfile;
  scout_report: ScoutReport;
  club_name: string;
  is_owned: boolean;
  listed: boolean;
  squad_status: "main" | "reserve";
  valuation_minor_units: number;
  asking_price_minor_units: number;
  projected_weekly_wage_minor_units: number;
  release_cost_minor_units: number;
  statistics?: Player["statistics"];
  contract: {
    expires_tick: number;
    games_remaining: number;
    weekly_wage_minor_units: number;
    promised_role: string;
    renewal_cooldown_until_tick: number | null;
    youth_contract?: boolean;
  };
  transfer_history?: TransferHistoryEntry[] | null;
  player_history?: PlayerHistoryEntry[] | null;
  renewal: {
    status: string;
    expired: boolean;
    attempts: number;
    attempts_remaining: number;
    minimum_weekly_wage_minor_units: number;
    minimum_signing_fee_minor_units: number;
  };
};
type ScoutReport = {
  current_ability: string;
  potential_ability: string | null;
  trend: "Up" | "Stable" | "Down" | null;
  summary: string;
};
type Economy = {
  shortlist?: ({
    key: string;
    name: string;
    available: boolean;
    position?: string;
    condition?: string;
    skill?: string;
    selection_key?: number | null;
    quoted?: boolean;
    restriction?: string | null;
  } & Partial<ShortlistCosts>)[];
  finance: {
    cash_minor_units: number;
    transfer_budget_minor_units: number;
    wage_budget_minor_units: number;
    overdraft_limit_minor_units: number;
    embargo: boolean;
    registration_limit: number;
    squad_limit: number;
    main_squad_count: number;
    reserve_squad_count: number;
    overall_squad_count: number;
    market_tick: number;
    reserved_transfer_funds_minor_units: number;
    available_transfer_funds_minor_units: number;
    available_wage_budget_minor_units: number;
    wage_budget_reallocation: {
      eligible: boolean;
      affordable: boolean;
      within_seasonal_limit: boolean;
      weekly_shortfall_minor_units: number;
      weeks_remaining: number;
      cost_minor_units: number;
    };
    budget_allocation: {
      weeks_remaining: number;
      weekly_payroll_minor_units: number;
      base_wage_budget_minor_units: number;
      maximum_wage_budget_minor_units: number;
      seasonal_wage_budget_headroom_minor_units: number;
      max_transfer_to_wage_weekly_minor_units: number;
      max_wage_to_transfer_weekly_minor_units: number;
    };
    budget_review?: {
      season: number;
      weekly_payroll_minor_units: number;
      wage_overage_minor_units: number;
      over_budget_weeks: number;
      status: string;
      warning: string | null;
    };
    overdraft_review?: {
      active: boolean;
      listed_player_count: number;
      warning: string | null;
    };
    ledger: {
      tick: number;
      category: string;
      amount_minor_units: number;
      balance_minor_units: number;
      description: string;
    }[];
    pending_bids: {
      player_key: number;
      player_name: string;
      amount_minor_units: number;
      status: string;
      minimum_weekly_wage_minor_units: number;
      minimum_signing_fee_minor_units: number;
      agent_fee_minor_units: number;
      reputation_concern?: boolean;
      rejection_reason?: string;
      requested_years: number;
      recommended_promised_role?: string;
    }[];
    free_agent_negotiations: {
      free_agent_key: string;
      player_name: string;
      status: string;
      minimum_weekly_wage_minor_units: number;
      minimum_signing_fee_minor_units: number;
      agent_fee_minor_units: number;
      reputation_concern?: boolean;
      rejection_reason?: string;
      requested_years: number;
      compensation_minor_units: number;
      recommended_promised_role?: string;
    }[];
    transfer_history?: TransferHistoryEntry[] | null;
    computer_transfers: ComputerTransfer[];
    last_contract_outcome?: {
      player_key: number;
      player_name: string;
      status: "agreed" | "rejected" | "failed" | "released";
      attempts: number;
      attempts_remaining: number;
      minimum_weekly_wage_minor_units: number;
      minimum_signing_fee_minor_units: number;
      agreed_weekly_wage_minor_units?: number;
      agreed_contract_years?: number;
      agreed_contract_games?: number;
      message: string;
    };
  };
  market: EconomyPlayer[];
  squad_contracts: EconomyPlayer[];
  youth_players: EconomyPlayer[];
  club_finances: Record<
    string,
    {
      balance_minor_units: number;
      transfer_budget_minor_units: number;
      available_transfer_funds_minor_units: number;
      wage_budget_minor_units: number;
      available_wage_budget_minor_units: number;
      squad_value_minor_units: number;
      overdraft_limit_minor_units: number;
    }
  >;
  club_directory: {
    name: string;
    division: string;
    country: string;
    reputation: string;
    default_formation: string;
    default_tactics: TeamTactics;
  }[];
  free_agents: {
    signing_eligibility?: SigningEligibility;
    free_agent_key: string;
    name: string;
    position: string;
    age: number;
    country: string;
    skill: string;
    skills: SkillProfile;
    scout_report: ScoutReport;
    statistics?: Player["statistics"];
    weekly_wage_minor_units: number;
    compensation_minor_units: number;
    transfer_history?: TransferHistoryEntry[] | null;
    player_history?: PlayerHistoryEntry[] | null;
  }[];
  incoming_offers: {
    offer_key: string;
    selection_key: number;
    player_name: string;
    club_name: string;
    amount_minor_units: number;
    valuation_minor_units: number;
    status: string;
    reviewed?: boolean;
    player_age: number;
    player_position: string;
    player_skill: string;
    weekly_wage_minor_units: number;
    contract_years_remaining: number;
    contract_games_remaining: number;
    interest_reason?: string;
  }[];
};
type WeeklyFinanceReport = {
  openingBalance: number;
  closingBalance: number;
  entries: Economy["finance"]["ledger"];
  transferBudget: number;
  wageBudget: number;
  actualWages: number;
  wageVariance: number;
  chairmanWarning: string | null;
  computerTransfers: ComputerTransfer[];
};
type AppointmentAnnouncement = {
  appointment_id: string;
  club_name: string;
  division: string;
  balance_minor_units: number;
  transfer_budget_minor_units: number;
  wage_budget_minor_units: number;
  available_wage_budget_minor_units: number;
  objective?: string;
  objective_detail?: string;
  inherited_position?: number;
  league_matches_remaining?: number;
  season: number;
  tick: number;
  chairman_quote: string;
  fan_quote: string;
};
type BoardAssessment = {
  season: number;
  week: number;
  objective: string;
  league_position: number;
  recent_points: number;
  confidence_change: number;
  match_reason?: string | null;
  decision: string;
  explanation: string;
  review_season?: number;
  review_week?: number;
};
type LivingCareer = {
  development?: {
    candidates: { player_key: number; name: string; position: string }[];
    role_options: string[];
    plans: {
      player_key: number;
      name: string;
      role: string;
      season: number;
      minutes: number;
      minutes_goal: number;
      completed: boolean;
      target_met: boolean;
      feedback: string;
      baseline_skill: string | null;
      current_skill: string | null;
    }[];
  };
  retirement_news?: string[];
  manager: {
    status: string;
    club_name: string | null;
    reputation: Record<string, string>;
    seasons: number;
    matches: number;
    wins: number;
    trophies: number;
    transfer_history?: TransferHistoryEntry[] | null;
    last_dismissal?: {
      club_name: string;
      reason: string;
      assessment?: BoardAssessment;
      season: number;
      week: number;
    } | null;
    history: ManagerSeason[];
  };
  board: {
    appointment_context?: {
      season: number;
      inherited_position: number;
      matches_remaining: number;
      objective: string;
      detail: string;
    };
    assessment?: BoardAssessment;
    objective: string;
    confidence: number;
    warning: string | null;
    dismissed: boolean;
    chairman: {
      name: string;
      wealth: string;
      attitude: string;
      patience: number;
      ambition: number;
      youth_focus: number;
    };
    expectations?: ClubExpectation[];
  };
  narrative?: {
    season: number;
    club_name: string;
    expectations: ClubExpectation[];
    current: MatchReport["season_narrative"];
  } | null;
  youth: {
    trialist_limit: number;
    pending_review_count: number;
    under_18_limit: number;
    under_18_count: number;
    senior_limit: number;
    senior_count: number;
    trialists: {
      trialist_key: string;
      name: string;
      position: string;
      age: number;
      country: string;
      skills: SkillProfile;
      trial_matches_remaining: number;
      trial_matches_completed: number;
      review_pending: boolean;
    }[];
  };
  stadium: {
    capacity: number;
    project: {
      target_capacity: number;
      cost_minor_units: number;
      home_matches_remaining: number;
    } | null;
    infrastructure_reputation: string;
    estimated_expansion_cost_minor_units: number;
  };
  ai_managers: {
    name: string;
    club_name: string;
    status: string;
    ability: number;
  }[];
  unemployed_managers: {
    manager_id: string;
    name: string;
    ability: number;
    reputation: string;
    status: string;
    previous_club_name: string | null;
  }[];
  manager_pressure: {
    name: string;
    club_name: string;
    division: string;
    position: number;
    expected_position: number;
    losing_streak: number;
    pressure: string;
  }[];
  vacancies: string[];
  job_search: {
    considering_moves?: boolean;
    offer?: { offer_id: string; club_name: string } | null;
    last_outcome: string | null;
    appointment_announcement?: AppointmentAnnouncement | null;
    recovery_club_name?: string | null;
    approaches: {
      approach_id: string;
      club_name: string;
      division: string;
      club_reputation?: string;
      objective: string;
      status: string;
      season: number;
    }[];
  };
  world_history: { season: number; event: string; club_name: string }[];
  manager_news: {
    type: "dismissal" | "appointment";
    headline: string;
    detail: string;
    club_name: string;
    manager_name: string;
    board_quote?: string;
    fan_quote?: string;
    replacement_manager?: string;
    player_manager?: boolean;
    dismissal_reason?: string;
  }[];
  season: number;
  week: number;
  stage: string;
  close_season_week: number;
  expired_contracts: string[];
};
type YouthTrialist = LivingCareer["youth"]["trialists"][number];

type ClubExpectation = {
  category: "league" | "cups" | "youth" | "identity" | "finance" | "rivalry";
  label: string;
  detail: string;
  status: "pending" | "ongoing" | "on-track" | "exceeding" | "at-risk";
  target_rank?: number;
};

type ClubSeasonHistory = {
  season: number;
  division: string;
  position: number;
  points: number;
  fa_cup: CupSeasonPerformance;
  league_cup: CupSeasonPerformance;
};
type View =
  | "dashboard"
  | "squad"
  | "clubs"
  | "team"
  | "competitions"
  | "fixtures"
  | "cups"
  | "statistics"
  | "report"
  | "market"
  | "decisions"
  | "finance"
  | "career"
  | "store"
  | "manual";
type MarketSection =
  | "listed"
  | "scouting"
  | "shortlist"
  | "negotiations"
  | "free"
  | "contracts"
  | "offers";
type LivingSection = "board" | "youth" | "manager" | "transfers" | "stadium";

type CommerceProduct = {
  key: string;
  name: string;
  kind: "credits" | "unlimited" | "chairman";
  price_minor: number;
  currency: "GBP";
  quantity?: number;
  cash_minor?: number;
};
type CommerceCatalogue = {
  enabled: boolean;
  provider: "stripe";
  products: CommerceProduct[];
  terms: { price_display: string; refunds: string };
};

const views: { key: View; label: string; hotkey: string | null }[] = [
  { key: "dashboard", label: "Office", hotkey: "1" },
  { key: "squad", label: "Squad", hotkey: "2" },
  { key: "team", label: "Pick team", hotkey: "3" },
  { key: "competitions", label: "Tables", hotkey: "4" },
  { key: "fixtures", label: "Fixtures", hotkey: "5" },
  { key: "cups", label: "Cups / Europe", hotkey: null },
  { key: "statistics", label: "Statistics", hotkey: "6" },
  { key: "clubs", label: "Clubs", hotkey: "7" },
  { key: "report", label: "Report", hotkey: "8" },
  { key: "market", label: "Market", hotkey: "9" },
  { key: "finance", label: "Finance", hotkey: null },
  { key: "career", label: "Career", hotkey: null },
  { key: "store", label: "Store", hotkey: "0" },
  { key: "manual", label: "Manual", hotkey: "M" },
];
function clubName(name?: string) {
  return name?.trim() || "Unknown Club";
}

function ColouredClubName({
  name,
  division,
}: {
  name: string;
  division?: string;
}) {
  const colourClass = divisionColourClass(division);

  return <span className={colourClass || undefined}>{clubName(name)}</span>;
}

function clubDivisionLookup(
  divisions: Football["divisions"],
  directory: Economy["club_directory"] = [],
): ClubDivisionLookup {
  return Object.fromEntries([
    ...divisions.flatMap((division) =>
      division.table.map((row) => [row.club_name, division.name] as const),
    ),
    ...directory.map((club) => [club.name, club.division] as const),
  ]);
}
function ordinal(value: number) {
  const suffix =
    value % 100 >= 11 && value % 100 <= 13
      ? "th"
      : value % 10 === 1
        ? "st"
        : value % 10 === 2
          ? "nd"
          : value % 10 === 3
            ? "rd"
            : "th";
  return `${value}${suffix}`;
}
function reputationLabel(reputation?: string) {
  return reputation === "World" ? "Worldwide" : (reputation ?? "Unknown");
}

export default function PlayerGame({ platform }: { platform: PlayerGamePlatform }) {
  const request = useMemo(
    () => platform.connection === "read-only" ? createReadOnlyPlayerGame((path, init) => platform.request(path, init)).request : disconnectedPlayerGame.request,
    [platform.connection, platform.request],
  );
  const loadCapability = platform.careerLoad;
  const matchCapability = platform.firstFriendly;
  const weeklyCapability = platform.weeklyAccounts;
  const decisionCapability = platform.clubDecisions;
  const reviewCapability = platform.offerReview;
  const [activeRecoveryFamily, setActiveRecoveryFamily] = useState<"review" | "decision" | "weekly" | "match" | null>(null);
  const activeRecoveryFamilyRef = useRef<"review" | "decision" | "weekly" | "match" | null>(null);
  function selectRecoveryFamily(family: "review" | "decision" | "weekly" | "match" | null) {
    activeRecoveryFamilyRef.current = family;
    setActiveRecoveryFamily(family);
  }
  const [nativeReview, setNativeReview] = useState<OfferReviewStatus | null>(null);
  const [reviewRecoveryCareer, setReviewRecoveryCareer] = useState<Career | null>(null);
  const [reviewResult, setReviewResult] = useState<OfferReview | null>(null);
  const [reviewBusy, setReviewBusy] = useState(false);
  const reviewBusyRef = useRef(false);
  const [nativeDecision, setNativeDecision] = useState<DecisionStatus | null>(null);
  const [decisionRecoveryCareer, setDecisionRecoveryCareer] = useState<Career | null>(null);
  const [decisionResult, setDecisionResult] = useState<ClubDecision | null>(null);
  const [decisionBusy, setDecisionBusy] = useState(false);
  const decisionBusyRef = useRef(false);
  const decisionOwnsStage = activeRecoveryFamily === "decision" && nativeDecision && ["unknown", "confirmed", "unavailable"].includes(nativeDecision.phase);
  const [nativeWeekly, setNativeWeekly] = useState<WeeklyStatus | null>(null);
  const [weeklyRecoveryCareer, setWeeklyRecoveryCareer] = useState<Career | null>(null);
  const [nativeMatch, setNativeMatch] = useState<NativeMatchStatus | null>(null);
  const [savedMatchSummary, setSavedMatchSummary] = useState<CompactMatchSummary | null>(null);
  const matchBusy = useRef(false);
  const careerViewGeneration = useRef(0);
  const localStorage = useMemo(() => scopedGameStorage(window.localStorage, loadCapability?.storageScope), [loadCapability]);
  const sessionStorage = useMemo(() => scopedGameStorage(window.sessionStorage, loadCapability?.storageScope), [loadCapability]);
  const [nativeLoad, setNativeLoad] = useState<CareerLoadStatus | null>(null);
  const [loadBusy, setLoadBusy] = useState(false);
  const loadBusyRef = useRef(false);
  const mounted = useRef(true);
  useEffect(() => { mounted.current = true; return () => { mounted.current = false; }; }, []);
  async function loadAction(item: Career, action: "begin" | "check" | "continue" | "resume") {
    if (!loadCapability || loadBusyRef.current) return;
    loadBusyRef.current = true;
    setLoadBusy(true);
    try {
      if (action === "begin") {
        const state = await loadCapability.begin(item.id);
        if (!mounted.current) return;
        setNativeLoad(state);
        // Only this still-live deliberate begin reply carries the normal-success authority.
        if (state.phase === "confirmed" && state.canResume) await openCareer(item, true);
        else setStatus("Load submitted. Check saved load to verify the outcome.");
      } else if (action === "check") {
        setNativeLoad(null);
        const state = await loadCapability.check(item.id);
        if (!mounted.current) return;
        setNativeLoad(state);
        setStatus(state.canContinue ? "Saved load verified. Continue to career when ready." : "The load is unresolved. Check saved load again before continuing.");
      } else {
        if (action === "continue") {
          setNativeLoad(null);
          const state = await loadCapability.confirm(item.id);
          if (!mounted.current) return;
          setNativeLoad(state);
          if (!state.canResume) throw new Error("Saved load acknowledgement is unavailable.");
        }
        await openCareer(item, true);
      }
    } catch (error) {
      if (!mounted.current) return;
      setNativeLoad(null);
      setStatus(error instanceof ApiRequestError ? error.message : "Saved load could not be verified. Refresh the save room to recover its status.");
      // Recover lost acknowledgement replies without acknowledging, resending or charging.
      try { const state = await loadCapability.status(); if (mounted.current) setNativeLoad(state); } catch { /* unavailable stays blocked */ }
    } finally { loadBusyRef.current = false; if (mounted.current) setLoadBusy(false); }
  }
  const [careers, setCareers] = useState<Career[]>([]);
  const [credits, setCredits] = useState<Credits | null>(null);
  const [career, setCareer] = useState<Career | null>(null);
  const careerRef = useRef<Career | null>(null);
  careerRef.current = career;
  const [deleteConfirmationId, setDeleteConfirmationId] = useState<
    number | null
  >(null);
  const [deletingCareerId, setDeletingCareerId] = useState<number | null>(null);
  const [football, setFootball] = useState<Football | null>(null);
  const footballRef = useRef<Football | null>(null);
  footballRef.current = football;
  const completedLeagueGames = football
    ? completedLeagueGamesForClub(
        football.club.division,
        football.club.name,
        football.fixtures,
      )
    : 0;
  const statisticsUnlocked = completedLeagueGames >= 4;
  const statisticsLockedMessage = `Division statistics become available after 4 league matches (${Math.min(completedLeagueGames, 4)} of 4 played).`;
  const [view, setView] = useState<View>("dashboard");
  const [status, setStatus] = useState("Loading save room…");
  const [authMode, setAuthMode] = useState<"login" | "register">("login");
  const [registrationState, setRegistrationState] = useState("");
  const [careerName, setCareerName] = useState("");
  const [careerSetup, setCareerSetup] = useState<CareerSetup | null>(null);
  const [careerStartMode, setCareerStartMode] = useState<
    "quick" | "choose" | null
  >(null);
  const [careerCountry, setCareerCountry] = useState("Europe");
  const [careerLeague, setCareerLeague] = useState("Euro Super League");
  const [careerClub, setCareerClub] = useState("");
  const [playerFilter, setPlayerFilter] = useState("All");
  const [selectedPlayer, setSelectedPlayer] = useState<number | null>(null);
  const [starting, setStarting] = useState<number[]>([]);
  const [bench, setBench] = useState<number[]>([]);
  const [formation, setFormation] = useState("4-4-2-standard");
  const [mentality, setMentality] = useState("balanced");
  const [teamTactics, setTeamTactics] =
    useState<TeamTactics>(defaultTeamTactics);
  const [individualTactics, setIndividualTactics] = useState<IndividualTactics>(
    {},
  );
  const [playbackMode, setPlaybackMode] = useState(() =>
    savedPlaybackMode(localStorage.getItem("gaffer-playback-mode")),
  );
  const [report, setReport] = useState<MatchReport | null>(null);
  const [archivedNeutralReport, setArchivedNeutralReport] =
    useState<MatchReport | null>(null);
  const [replayReturnStage, setReplayReturnStage] = useState<
    "none" | "season-review" | null
  >(null);
  const [historicalSeason, setHistoricalSeason] =
    useState<ManagerSeason | null>(null);
  const [offerNotice, setOfferNotice] = useState<{
    title: string;
    message: string;
    id: string;
  } | null>(null);
  const [savedAssistantReport, setSavedAssistantReport] =
    useState<SavedAssistantReport | null>(null);
  const [matchInProgress, setMatchInProgress] = useState(false);
  const [matchDayStage, setMatchDayStage] = useState<MatchDayStage>("none");
  const previousMatchDayStage = useRef(matchDayStage);
  const gameScreenRef = useRef<HTMLElement>(null);
  useLayoutEffect(() => {
    if (
      previousMatchDayStage.current === "assistant" &&
      matchDayStage !== "assistant"
    ) {
      gameScreenRef.current?.focus({ preventScroll: true });
      gameScreenRef.current?.scrollIntoView({
        block: "start",
        behavior: "instant",
      });
    }
    previousMatchDayStage.current = matchDayStage;
  }, [matchDayStage]);
  const [postMatchContinueCountdown, setPostMatchContinueCountdown] = useState<
    number | null
  >(null);
  const postMatchContinueAction = useRef<(() => void) | null>(null);
  postMatchContinueAction.current = null;
  const [weeklyFinanceReport, setWeeklyFinanceReport] =
    useState<WeeklyFinanceReport | null>(null);
  const [postMatchAccountsProcessed, setPostMatchAccountsProcessed] =
    useState(false);
  const [appointmentAnnouncement, setAppointmentAnnouncement] =
    useState<AppointmentAnnouncement | null>(null);
  const [processingWeeklyFinances, setProcessingWeeklyFinances] =
    useState(false);
  const processingWeeklyFinancesRef = useRef(false);
  const [processingMatchSubmission, setProcessingMatchSubmission] =
    useState(false);
  const processingMatchSubmissionRef = useRef(false);
  const [trialistReviewDestination, setTrialistReviewDestination] = useState<
    "office" | "season-review"
  >("office");
  const [seasonReviewMovementsVisible, setSeasonReviewMovementsVisible] =
    useState(false);
  const [processingLivingCommand, setProcessingLivingCommand] = useState(false);
  const processingLivingCommandRef = useRef(false);
  const [processingPreseasonWeek, setProcessingPreseasonWeek] = useState<
    string | null
  >(null);
  const [economy, setEconomy] = useState<Economy | null>(null);
  const [pendingEconomyCommand, setPendingEconomyCommand] = useState<Record<
    string,
    unknown
  > | null>(null);
  const processingEconomyCommand = pendingEconomyCommand !== null;
  const processingEconomyCommandRef = useRef(false);
  const [living, setLiving] = useState<LivingCareer | null>(null);
  const [catalogue, setCatalogue] = useState<CommerceCatalogue | null>(null);
  const [marketSection, setMarketSection] = useState<MarketSection>("listed");
  const [livingSection, setLivingSection] = useState<LivingSection>("board");
  const [careerAttention, setCareerAttention] = useState<"approach" | null>(
    null,
  );
  const [clubBrowserTarget, setClubBrowserTarget] = useState<string | null>(
    null,
  );
  const [largeText, setLargeText] = useState(false);
  const [reducedMotion, setReducedMotion] = useState(false);
  const compactPostMatch =
    report !== null &&
    (report.playback_mode === "instant" ||
      (!report.cup_final &&
        !report.neutral_final &&
        !matchCompletedSeason(report)));
  const postMatchNavigationLocked = locksCareerNavigationDuringPostMatch(
    matchDayStage,
    report !== null,
    report?.season_completed === true,
  );
  const postMatchAutoContinueStart = postMatchAutoContinueSeconds(
    matchDayStage,
    report !== null,
    report?.season_completed === true,
    matchInProgress ||
      (Boolean(weeklyCapability) && !postMatchAccountsProcessed) ||
      processingWeeklyFinances ||
      processingLivingCommand ||
      (matchDayStage === "newspaper" && compactPostMatch) ||
      (matchDayStage === "trialists" &&
        ((living?.youth.trialists.filter((p) => p.review_pending === true).length ?? 0) > 0 ||
          (economy?.squad_contracts.some((player) => player.is_owned && player.age >= 18 && player.renewal.expired) ??
            false))),
  );
  useEffect(() => {
    if (!career || !report || replayReturnStage !== null) return;
    if (
      ![
        "none",
        "lineups",
        "newspaper",
        "league-table",
        "european-results",
        "season-review",
        "assistant",
      ].includes(matchDayStage)
    ) {
      return;
    }
    try {
      sessionStorage.setItem(
        `gaffer-live-match-${career.id}`,
        JSON.stringify({
          ...report,
          recovery_stage: matchDayStage,
          recovery_match_in_progress: matchInProgress,
          recovery_accounts_processed: postMatchAccountsProcessed,
        }),
      );
    } catch {
      // The in-memory flow remains available when browser storage is full.
    }
  }, [
    career,
    postMatchAccountsProcessed,
    matchDayStage,
    matchInProgress,
    replayReturnStage,
    report,
  ]);
  useEffect(() => {
    setPostMatchContinueCountdown(postMatchAutoContinueStart);
    if (postMatchAutoContinueStart === null) return;

    const startedAt = performance.now();
    const timer = window.setInterval(() => {
      const remaining = postMatchCountdownRemaining(
        performance.now() - startedAt,
      );
      setPostMatchContinueCountdown(remaining);
      if (remaining === null) {
        window.clearInterval(timer);
        postMatchContinueAction.current?.();
      }
    }, 100);

    return () => window.clearInterval(timer);
  }, [matchDayStage, postMatchAutoContinueStart]);
  const isViewingCurrentMatch =
    matchInProgress ||
    [
      "newspaper",
      "league-table",
      "european-results",
      "finance",
      "trialists",
      "assistant",
    ].includes(matchDayStage);
  const currentCareerClock = career
    ? careerHeaderClock(
        { season: career.season, week: career.game_week },
        football?.calendar?.calendar
          ? {
              season: football.calendar.calendar.season,
              week: football.calendar.calendar.week,
            }
          : null,
        living ? { season: living.season, week: living.week } : null,
      )
    : { season: 1, week: 1 };
  const displayedGameWeek = isViewingCurrentMatch
    ? (report?.match_week ?? currentCareerClock.week)
    : currentCareerClock.week;
  const displayedSeason = isViewingCurrentMatch
    ? (report?.season_narrative?.season ??
      report?.season_review?.season ??
      currentCareerClock.season)
    : currentCareerClock.season;
  const competitiveSeasonStarted =
    football?.fixtures.some(
      (fixture) =>
        fixture.competition !== "Pre-season friendly" &&
        fixture.home_goals !== null,
    ) ?? false;
  const careerPeriod = careerPeriodLabel(
    living?.stage,
    displayedGameWeek,
    competitiveSeasonStarted,
  );

  async function loadLibrary() {
    try {
      const [library, wallet, shop, setup, savedLoad] = await Promise.all([
        request<{ careers: Career[] }>("/careers"),
        request<Credits>("/me/credits"),
        request<CommerceCatalogue>("/commerce/catalogue"),
        request<CareerSetup>("/career-setup"),
        loadCapability ? loadCapability.status() : Promise.resolve(null),
      ]);
      if (!mounted.current) return;
      setNativeLoad(savedLoad);
      setCareers(library.data.careers);
      setCredits(wallet.data);
      setCatalogue(shop.data);
      setCareerSetup(setup.data);
      setStatus("");
      const routeCareer = Number(
        window.location.hash.match(/career\/(\d+)/)?.[1],
      );
      const linkedCareer = library.data.careers.find(
        (item) => item.id === routeCareer,
      );
      if (!loadCapability && linkedCareer && career?.id !== linkedCareer.id)
        await openCareer(linkedCareer);
    } catch (error) {
      setStatus(
        error instanceof ApiRequestError && error.status === 401
          ? "SIGN_IN"
          : "The save room is temporarily unavailable. Press R to retry.",
      );
    }
  }

  useEffect(() => {
    // Initial session hydration deliberately runs once; retries are explicit.
    // oxlint-disable-next-line react/set-state-in-effect
    void loadLibrary();
    // oxlint-disable-next-line react-hooks/exhaustive-deps
  }, []);
  useEffect(() => {
    const navigate = () => {
      const route = window.location.hash.replace(/^#\/?/, "").split("/");
      const routeView = route.at(-1) as View;
      if (matchInProgress) {
        setView("report");
        return;
      }
      if (postMatchNavigationLocked) return;
      if (
        views.some(({ key }) => key === routeView) &&
        (routeView !== "statistics" || statisticsUnlocked)
      )
        setView(routeView);
      else if (routeView === "statistics") {
        setView("dashboard");
        setStatus(statisticsLockedMessage);
      }
    };
    navigate();
    window.addEventListener("hashchange", navigate);
    return () => window.removeEventListener("hashchange", navigate);
  }, [
    matchInProgress,
    postMatchNavigationLocked,
    statisticsLockedMessage,
    statisticsUnlocked,
  ]);
  useEffect(() => {
    const handle = (event: globalThis.KeyboardEvent) => {
      if (historicalSeason) return;
      if (
        event.target instanceof HTMLInputElement ||
        event.target instanceof HTMLSelectElement
      )
        return;
      if (matchInProgress || postMatchNavigationLocked) return;
      if (
        event.key === "Escape" &&
        career &&
        !document.querySelector('[role="dialog"]')
      ) {
        void returnToSaveRoom();
        return;
      }
      const pressedKey =
        event.key.length === 1 ? event.key.toUpperCase() : event.key;
      const destination = views.find(
        ({ hotkey }) => hotkey !== null && hotkey === pressedKey,
      );
      if (
        destination &&
        footballRef.current &&
        (destination.key !== "statistics" || statisticsUnlocked)
      )
        navigate(destination.key);
      if (event.key.toLowerCase() === "r" && status) void loadLibrary();
    };
    window.addEventListener("keydown", handle);
    return () => window.removeEventListener("keydown", handle);
    // The handler is rebound only when its observable keyboard state changes.
    // oxlint-disable-next-line react-hooks/exhaustive-deps
  }, [
    career,
    football,
    historicalSeason,
    living?.manager.status,
    matchInProgress,
    postMatchNavigationLocked,
    statisticsUnlocked,
    status,
  ]);

  function navigate(next: View) {
    if (matchInProgress && next !== "report") {
      setStatus("The match is in progress. Wait for the final whistle.");
      return;
    }
    if (postMatchNavigationLocked && next !== "report") {
      setStatus(
        "Post-match review · follow the yellow buttons to return to the manager office.",
      );
      return;
    }
    if (
      living?.manager.status === "unemployed" &&
      ![
        "dashboard",
        "career",
        "competitions",
        "fixtures",
        "statistics",
        "clubs",
        "store",
        "manual",
      ].includes(next)
    ) {
      setLivingSection("manager");
      setView("career");
      window.location.hash = career ? `/career/${career.id}/career` : "/career";
      setStatus("You need a new appointment before managing a club.");
      return;
    }
    if (next === "statistics" && !statisticsUnlocked) {
      setStatus(statisticsLockedMessage);
      return;
    }
    setView(next);
    window.location.hash = career ? `/career/${career.id}/${next}` : `/${next}`;
  }

  function checkout(_product: CommerceProduct) {
    setStatus("Apple purchases are not available in this build.");
  }

  async function authenticate(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const form = new FormData(event.currentTarget);
    try {
      const response = await request<{ registration_state?: string }>(
        `/auth/${authMode === "login" ? "login" : "register"}`,
        {
          method: "POST",
          body: JSON.stringify({
            email: form.get("email"),
            password: form.get("password"),
            password_confirmation: form.get("password_confirmation"),
          }),
        },
      );
      if (authMode === "register") {
        setRegistrationState(
          response.data.registration_state ?? "pending_email",
        );
        return;
      }
      setStatus("Loading save room…");
      await loadLibrary();
    } catch {
      setStatus(
        authMode === "login"
          ? "Email or password was not accepted."
          : "Registration could not be completed.",
      );
    }
  }

  async function logout() {
    setStatus("Signing out…");
    try {
      await request<{ authenticated: false }>("/auth/logout", {
        method: "POST",
      });
      for (const key of Object.keys(window.sessionStorage)) {
        const prefix = loadCapability ? `${loadCapability.storageScope}:gaffer-` : "gaffer-";
        if (key.startsWith(prefix)) window.sessionStorage.removeItem(key);
      }
      setCareers([]);
      setCareer(null);
      setFootball(null);
      setEconomy(null);
      setLiving(null);
      setReport(null);
      setSavedAssistantReport(null);
      setMatchInProgress(false);
      setMatchDayStage("none");
      setView("dashboard");
      window.location.hash = "";
      setStatus("SIGN_IN");
    } catch {
      setStatus("Logout failed. Please try again.");
    }
  }

  async function createCareer(event: FormEvent) {
    event.preventDefault();
    if (!careerClub) {
      setStatus("Choose Quick Start or select a league and club first.");
      return;
    }
    try {
      await request("/careers", {
        method: "POST",
        body: JSON.stringify({
          name: careerName,
          country: careerCountry,
          club_name: careerClub,
        }),
      });
      setCareerName("");
      setCareerStartMode(null);
      setCareerCountry("Europe");
      setCareerLeague("Euro Super League");
      setCareerClub("");
      await loadLibrary();
    } catch {
      setStatus(
        "The career could not be created. Check the name and try again.",
      );
    }
  }

  function chooseQuickStart() {
    const clubs =
      careerSetup?.leagues.find(
        ({ country, name }) =>
          country === "England" && name === "Premier League",
      )?.clubs ?? [];
    if (clubs.length === 0) return;
    const random = new Uint32Array(1);
    crypto.getRandomValues(random);
    setCareerStartMode("quick");
    setCareerCountry("England");
    setCareerLeague("Premier League");
    setCareerClub(clubs[random[0] % clubs.length].name);
  }
  const countryLeagues =
    careerSetup?.leagues.filter(({ country }) => country === careerCountry) ??
    [];
  const selectedCareerClub = countryLeagues
    .flatMap(({ name: league, clubs }) =>
      clubs.map((club) => ({ ...club, league })),
    )
    .find(({ name }) => name === careerClub);

  async function manualSave(item: Career) {
    if (uncertainWriteRef.current && item.id === career?.id) return;
    const slotName = window.prompt("Name this manual save:");
    if (!slotName) return;
    try {
      await request(`/careers/${item.id}/manual-saves`, {
        method: "POST",
        body: JSON.stringify({
          slot_name: slotName,
          expected_version: item.version,
          idempotency_key: crypto.randomUUID(),
        }),
      });
      setStatus("Manual save complete.");
      await loadLibrary();
    } catch (error) {
      if (error instanceof ApiRequestError) {
        if (error.status === 409) await loadLibrary();
        setStatus(error.message);
      } else {
        setStatus("Manual save failed.");
      }
    }
  }

  async function deleteCareer(item: Career) {
    if (deleteConfirmationId !== item.id) {
      setDeleteConfirmationId(item.id);
      setStatus(`Confirm permanent deletion of “${item.name}”.`);
      return;
    }

    setDeletingCareerId(item.id);
    try {
      await request<{ deleted_career_id: number }>(`/careers/${item.id}`, {
        method: "DELETE",
      });
      localStorage.removeItem(`gaffer-lineup-${item.id}`);
      sessionStorage.removeItem(`gaffer-live-match-${item.id}`);
      setCareers((current) =>
        current.filter((savedCareer) => savedCareer.id !== item.id),
      );
      setDeleteConfirmationId(null);
      setStatus(`“${item.name}” was permanently deleted.`);
    } catch (error) {
      setStatus(
        error instanceof ApiRequestError
          ? error.message
          : "The saved career could not be deleted.",
      );
    } finally {
      setDeletingCareerId(null);
    }
  }

  async function returnToSaveRoom() {
    careerViewGeneration.current += 1;
    window.location.hash = "";
    setStatus("Refreshing save room…");
    await loadLibrary();
    setFootball(null);
    setCareer(null);
  }

  async function readCareerSnapshot(itemID: number, version: number, assertCurrent: () => Promise<void>) {
    const hydration = await coherentCareerRead(request, { id: itemID, version }, async () => Promise.all([
      request<{ club: Football["club"] }>(`/careers/${itemID}/football/club`),
      request<Football["squad"]>(`/careers/${itemID}/football/squad`),
      request<{ divisions: Football["divisions"] }>(`/careers/${itemID}/football/divisions`),
      request<{ fixtures: Football["fixtures"] }>(`/careers/${itemID}/football/fixtures`),
      request<Football["calendar"]>(`/careers/${itemID}/football/calendar`),
      request<Economy>(`/careers/${itemID}/economy`),
      request<LivingCareer>(`/careers/${itemID}/living-career`),
    ]));
    const wallet = await request<Credits>("/me/credits");
    await assertCurrent();
    const [club, squad, divisions, fixtures, calendar, economyResponse, livingResponse] = hydration.result;
    return { career: hydration.career as Career, football: { club: club.data.club, squad: squad.data, divisions: divisions.data.divisions, fixtures: fixtures.data.fixtures, calendar: calendar.data }, economy: economyResponse.data, living: livingResponse.data, credits: wallet.data };
  }

  async function refreshNativeStages(id: number, isLive: () => boolean) {
    const generation = careerViewGeneration.current;
    const hash = window.location.hash;
    const current = () => mounted.current && generation === careerViewGeneration.current && window.location.hash === hash && isLive();
    if (!current()) throw new ApiRequestError(409, "The game view changed. Reopen the saved career.");
    // Native status actors share one nonblocking journal admission.
    const review = await (reviewCapability?.status(id) ?? null);
    if (!current()) throw new ApiRequestError(409, "The game view changed. Reopen the saved career.");
    const decision = await (decisionCapability?.status(id) ?? null);
    if (!current()) throw new ApiRequestError(409, "The game view changed. Reopen the saved career.");
    const weekly = await (weeklyCapability?.status(id) ?? null);
    if (!current()) throw new ApiRequestError(409, "The game view changed. Reopen the saved career.");
    const match = await (matchCapability?.status(id) ?? null);
    if (!current()) throw new ApiRequestError(409, "The game view changed. Reopen the saved career.");
    const pending = review && (review.phase === "unknown" || review.phase === "unavailable" && review.reason !== "offer_review_batch_unavailable") ? "review" : decision && ["unknown", "unavailable"].includes(decision.phase) ? "decision"
      : weekly && ["unknown", "unavailable"].includes(weekly.phase) ? "weekly"
      : match && ["unknown", "unavailable"].includes(match.phase) ? "match" : null;
    const family = pending ?? (review?.phase === "confirmed" ? "review" : match?.phase === "confirmed" && weekly?.phase === "due" && !report && !savedMatchSummary ? "match" : weekly?.phase === "due" ? "weekly" : decision?.phase === "confirmed" ? "decision" : weekly?.phase === "confirmed" ? "weekly" : match?.phase === "confirmed" ? "match" : null);
    if (!current()) throw new ApiRequestError(409, "The game view changed. Reopen the saved career.");
    {
      setNativeReview(review);
      setNativeDecision(decision);
      setNativeWeekly(weekly);
      setNativeMatch(match);
      selectRecoveryFamily(family);
    }
    return { review, decision, weekly, match, family };
  }

  async function openCareer(item: Career, restoreOffice = false) {
    setReport(null);
    setSavedMatchSummary(null);
    setMatchInProgress(false);
    setMatchDayStage("none");
    const generation = ++careerViewGeneration.current;
    const hash = window.location.hash;
    const live = () => mounted.current && careerViewGeneration.current === generation && window.location.hash === hash;
    setReviewResult(null);
    setNativeReview(null);
    setReviewRecoveryCareer(null);
    setDecisionResult(null);
    setNativeDecision(null);
    setNativeMatch(null);
    selectRecoveryFamily(null);
    setDecisionRecoveryCareer(null);
    setWeeklyFinanceReport(null);
    setWeeklyRecoveryCareer(null);
    setNativeWeekly(null);
    setStatus("Loading club records…");
    setHistoricalSeason(null);
    if (!restoreOffice) {
      setPostMatchAccountsProcessed(false);
      setWeeklyFinanceReport(null);
    }
    try {
      if (!loadCapability) throw new ApiRequestError(403, "Career loading requires saved-load recovery on a verified native connection.");
      const stages = await refreshNativeStages(item.id, live);
      if (!live()) return false;
      if (stages.family === "review") {
        setReviewRecoveryCareer(item);
        setStatus("Use the latest saved offer review recovery to continue for free.");
        return false;
      }
      if (stages.family === "decision") {
        setDecisionRecoveryCareer(item);
        setStatus("Use the latest saved Club Decision recovery to continue for free.");
        return false;
      }
      if (stages.family === "weekly" && stages.weekly?.phase !== "due") {
        setWeeklyRecoveryCareer(item);
        setStatus("Use the latest saved weekly accounts recovery to continue for free.");
        return false;
      }
      const authorized = await loadCapability.resume(item.id);
      const snapshot = await readCareerSnapshot(item.id, authorized.version, loadCapability.assertCurrent);
      if (!live()) return false;
      item = snapshot.career;
      setCredits(snapshot.credits);
      const livingResponse = { data: snapshot.living };
      const economyResponse = { data: snapshot.economy };
      const loaded = snapshot.football;
      setCareer(item);
      setFootball(loaded);
      setEconomy(economyResponse.data);
      setLiving(livingResponse.data);
      if (restoreOffice) {
        sessionStorage.removeItem(`gaffer-live-match-${item.id}`);
        setReport(null);
        setMatchInProgress(false);
        setMatchDayStage("none");
        setPostMatchAccountsProcessed(false);
        setWeeklyFinanceReport(null);
      }
      try {
        const archived = JSON.parse(
          sessionStorage.getItem(`gaffer-neutral-replay-${item.id}`) ?? "null",
        );
        setArchivedNeutralReport(
          archived?.neutral_final === true && isPlayableMatchReport(archived)
            ? (archived as MatchReport)
            : null,
        );
      } catch {
        sessionStorage.removeItem(`gaffer-neutral-replay-${item.id}`);
        setArchivedNeutralReport(null);
      }
      try {
        const savedAssistant = JSON.parse(
          sessionStorage.getItem(`gaffer-assistant-report-${item.id}`) ??
            "null",
        ) as SavedAssistantReport | null;
        setSavedAssistantReport(
          isAssistantSquadReport(savedAssistant) &&
            (!savedAssistant.match ||
              [
                savedAssistant.match.home_club,
                savedAssistant.match.away_club,
              ].includes(loaded.club.name))
            ? savedAssistant
            : null,
        );
      } catch {
        sessionStorage.removeItem(`gaffer-assistant-report-${item.id}`);
        setSavedAssistantReport(null);
      }
      const appointment =
        livingResponse.data.job_search.appointment_announcement ?? null;
      if (appointment) {
        setAppointmentAnnouncement(appointment);
        setMatchDayStage("appointment");
      } else {
        setAppointmentAnnouncement(null);
      }
      setSelectedPlayer(loaded.squad.players[0]?.selection_key ?? null);
      const available = loaded.squad.players.filter(
        (player) => player.availability === "Available",
      );
      const clubFormation = loaded.club.default_formation ?? "4-4-2-standard";
      const initial = autoSelectLineup(available, clubFormation);
      const saved = localStorage.getItem(`gaffer-lineup-${item.id}`);
      const draft = saved
        ? (JSON.parse(saved) as {
            starting: number[];
            bench: number[];
            formation: string;
            mentality: string;
            tactics?: TeamTactics;
            individual_tactics?: IndividualTactics;
          })
        : null;
      const loadedFormation =
        draft?.formation === "4-4-2"
          ? "4-4-2-standard"
          : (draft?.formation ?? clubFormation);
      const loadedSelection = draft
        ? reconcileSavedLineup(
            loaded.squad.players,
            loadedFormation,
            draft.starting,
            draft.bench,
          )
        : { starting: initial, bench: autoSelectBench(available, initial) };
      setStarting(loadedSelection.starting);
      setBench(loadedSelection.bench);
      setFormation(loadedFormation);
      setMentality(draft?.mentality ?? "balanced");
      setTeamTactics({
        ...defaultTeamTactics,
        ...(loaded.club.default_tactics ?? {}),
        ...(draft?.tactics ?? {}),
      });
      setIndividualTactics(draft?.individual_tactics ?? {});
      setStatus("");
      const storedMatch = restoreOffice || matchCapability
        ? null
        : sessionStorage.getItem(`gaffer-live-match-${item.id}`);
      if (storedMatch) {
        try {
          const restoredReport: unknown = JSON.parse(storedMatch);
          if (!isMatchReportForClub(restoredReport, loaded.club.name)) {
            throw new Error("Stored match report is incomplete");
          }
          const recovery = matchRecoveryState(restoredReport);
          setReport(restoredReport as MatchReport);
          setMatchDayStage(recovery.stage);
          setMatchInProgress(recovery.matchInProgress);
          setPostMatchAccountsProcessed(recovery.accountsProcessed);
          setView(recovery.matchInProgress ? "report" : "dashboard");
          window.location.hash = `/career/${item.id}/${recovery.matchInProgress ? "report" : "dashboard"}`;
          setStatus(
            recovery.matchInProgress
              ? "Match in progress · club navigation locked"
              : `Saved result restored · ${String((restoredReport as MatchReport).home_club)} ${String((restoredReport as MatchReport).home_goals)}–${String((restoredReport as MatchReport).away_goals)} ${String((restoredReport as MatchReport).away_club)}`,
          );
          uncertainWriteRef.current = false;
          setUncertainWrite(null);
          return true;
        } catch {
          sessionStorage.removeItem(`gaffer-live-match-${item.id}`);
        }
      }
      const linkedView = window.location.hash.match(
        new RegExp(`career/${item.id}/([^/]+)$`),
      )?.[1] as View | undefined;
      const loadedStatisticsUnlocked =
        completedLeagueGamesForClub(
          loaded.club.division,
          loaded.club.name,
          loaded.fixtures,
        ) >= 4;
      const destination =
        livingResponse.data.manager.status === "unemployed"
          ? "dashboard"
          : !restoreOffice &&
              linkedView &&
              views.some(({ key }) => key === linkedView) &&
              (linkedView !== "statistics" || loadedStatisticsUnlocked)
            ? linkedView
            : "dashboard";
      if (livingResponse.data.manager.status === "unemployed") {
        setLivingSection("manager");
      }
      setView(destination);
      window.location.hash = `/career/${item.id}/${destination}`;
      uncertainWriteRef.current = false;
      setUncertainWrite(null);
      return true;
    } catch (error) {
      if (!live()) return false;
      if (error instanceof ApiRequestError && error.status === 402) {
        setView("store");
        window.location.hash = "/store";
        setStatus(
          "You need a load game credit to open a career. Choose a package below.",
        );
        return;
      }
      if (!live()) return false;
      setCareer(null);
      setFootball(null);
      setStatus(error instanceof ApiRequestError ? error.message : "Career reads are unavailable. Resume saved career again for free.");
      return false;
    }
  }

  const [recoveringCareer, setRecoveringCareer] = useState(false);
  const [uncertainWrite, setUncertainWrite] = useState<string | null>(null);
  const uncertainWriteRef = useRef(false);
  function requireSavedStateRefresh(error: unknown) {
    if (!writeOutcomeIsUncertain(error)) return;
    uncertainWriteRef.current = true;
    const reference =
      error instanceof ApiRequestError
        ? `Server response ${error.status}${error.requestId ? ` · Reference ${error.requestId}` : ""}. `
        : "The server response could not be confirmed. ";
    setUncertainWrite(
      `${reference}Refresh the saved career before trying another instruction. The previous instruction may already have been saved.`,
    );
  }
  async function restoreSavedOffice() {
    if (!career || recoveringCareer) return;
    setRecoveringCareer(true);
    try {
      const library = await request<{ careers: Career[] }>("/careers");
      const saved = library.data.careers.find((item) => item.id === career.id);
      if (!saved) throw new Error("The saved career could not be found.");
      if (await openCareer(saved, true)) {
        uncertainWriteRef.current = false;
        setUncertainWrite(null);
        setStatus(
          "Saved career restored · check fixtures and contracts before continuing.",
        );
      }
    } catch {
      setStatus(
        "The saved career could not be refreshed. Try returning to the office again.",
      );
    } finally {
      setRecoveringCareer(false);
    }
  }

  async function resumeNativeDecision(item: Career, hash: string) {
    if (!decisionCapability || activeRecoveryFamilyRef.current === "review") throw new Error("Use saved offer review recovery for the latest stage.");
    const generation = careerViewGeneration.current;
    const live = () => generation === careerViewGeneration.current && mounted.current && window.location.hash === hash && (!careerRef.current || careerRef.current.id === item.id);
    const result = await decisionCapability.resume(item.id);
    if (!live()) return null;
    await refreshNativeStages(item.id, live);
    if (!live()) return null;
    const snapshot = await readCareerSnapshot(item.id, result.resultingVersion, decisionCapability.assertCurrent);
    if (!live()) return null;
    const pendingContracts = snapshot.economy.squad_contracts.filter((p) => p.is_owned && p.contract.games_remaining === 0).length;
    const requiredContracts = snapshot.economy.squad_contracts.filter((p) => p.is_owned && p.age >= 18 && p.renewal.expired).length;
    const pendingAcademy = snapshot.living.youth.trialists.filter((p) => p.review_pending === true).length;
    if (result.decision.expired_contract_count !== pendingContracts || pendingAcademy !== result.decision.pending_academy_review_count) throw new ApiRequestError(409, "Saved decision queues changed. Resume saved decision again for free.");
    setCareer(snapshot.career);
    setFootball(snapshot.football);
    setEconomy(snapshot.economy);
    setLiving(snapshot.living);
    setCredits(snapshot.credits);
    setDecisionResult(result.decision);
    setDecisionRecoveryCareer(null);
    setSavedMatchSummary(null);
    setMatchInProgress(false);
    setPostMatchAccountsProcessed(true);
    const pending = requiredContracts + pendingAcademy > 0;
    setMatchDayStage(pending ? "trialists" : "none");
    setTrialistReviewDestination("office");
    setView(pending ? "report" : "dashboard");
    if (!pending) setReport(null);
    window.location.hash = `/career/${item.id}/${pending ? "report" : "dashboard"}`;
    setStatus(result.decision.contract_outcome?.message ?? (pending ? "Academy decision saved. Choose the remaining Club Decisions." : "Club Decisions complete · saved manager office."));
    return snapshot;
  }
  async function submitNativeDecision(input: ClubDecisionInput) {
    if (!career || !decisionCapability || reviewBusyRef.current || activeRecoveryFamilyRef.current === "review" && !reviewResult || decisionBusyRef.current || processingEconomyCommandRef.current || processingLivingCommandRef.current || uncertainWriteRef.current) return null;
    const item = career, hash = window.location.hash;
    const generation = careerViewGeneration.current;
    const live = () => generation === careerViewGeneration.current && mounted.current && careerRef.current?.id === item.id && window.location.hash === hash;
    decisionBusyRef.current = true;
    setDecisionBusy(true);
    try {
      setDecisionResult(null);
      setNativeDecision(null);
      selectRecoveryFamily("decision");
      const state = await decisionCapability.begin(item.id, item.version, input);
      if (!live()) return null;
      setNativeDecision(state);
      if (state.phase === "confirmed" && state.canResume) return await resumeNativeDecision(item, hash);
      setStatus("The decision outcome is unresolved. Close any open offer and use Check saved decision.");
      return null;
    } catch (error) {
      if (!live()) return null;
      setStatus(error instanceof ApiRequestError ? error.message : "The decision could not be verified. Use saved decision recovery.");
      try { await refreshNativeStages(item.id, live); } catch { /* No fallback mutation. */ }
      return null;
    } finally { decisionBusyRef.current = false; if (mounted.current) setDecisionBusy(false); }
  }
  async function recoverNativeDecision(action: "status" | "check" | "continue" | "resume") {
    const item = decisionRecoveryCareer ?? career;
    if (!item || !decisionCapability || decisionBusyRef.current) return;
    const hash = window.location.hash;
    const generation = careerViewGeneration.current;
    const live = () => generation === careerViewGeneration.current && mounted.current && window.location.hash === hash && (!careerRef.current || careerRef.current.id === item.id);
    decisionBusyRef.current = true;
    setDecisionBusy(true);
    try {
      if (action === "status") { await refreshNativeStages(item.id, live); return; }
      if (action === "resume") await resumeNativeDecision(item, hash);
      else if (action === "continue") {
        const state = await decisionCapability.confirm(item.id);
        if (!live()) return;
        setNativeDecision(state);
        if (state.canResume) await resumeNativeDecision(item, hash);
      } else {
        setNativeDecision(null);
        const state = await decisionCapability[action](item.id);
        if (live()) setNativeDecision(state);
      }
    } catch (error) {
      if (!live()) return;
      setStatus(error instanceof ApiRequestError ? error.message : "Saved decision reads are unavailable. Resume saved decision for free.");
      try { await refreshNativeStages(item.id, live); } catch { /* Keep recovery unavailable; never resend. */ }
    } finally { decisionBusyRef.current = false; if (mounted.current) setDecisionBusy(false); }
  }

  async function economyCommand(
    command: Record<string, unknown>,
    onError?: (message: string) => void,
  ): Promise<Economy | null> {
    const expired = economy?.squad_contracts.some((p) => p.is_owned && p.selection_key === command.player_key && p.renewal.expired && p.age >= 18);
    if (decisionCapability && expired && (command.operation === "renew" || command.operation === "release-player")) {
      const input = command.operation === "renew" ? { decisionAction: "renew", player_key: command.player_key, weekly_wage_minor_units: command.weekly_wage_minor_units, signing_fee_minor_units: command.signing_fee_minor_units, years: command.years } : { decisionAction: "release-expired-player", player_key: command.player_key };
      const snapshot = await submitNativeDecision(input as ClubDecisionInput);
      return snapshot?.economy ?? null;
    }
    if (uncertainWriteRef.current) {
      onError?.(
        "Refresh the saved career before submitting another instruction.",
      );
      return null;
    }
    if (!career) {
      onError?.("No active career is available for this squad change.");
      return null;
    }
    if (
      processingEconomyCommandRef.current ||
      processingLivingCommandRef.current
    ) {
      const message =
        "Another club decision is being saved. Wait for it to finish before submitting the next one.";
      setStatus(message);
      onError?.(message);
      return null;
    }
    processingEconomyCommandRef.current = true;
    setPendingEconomyCommand(command);
    const operation = String(command.operation);
    const editingShortlist =
      operation === "shortlist-player" ||
      operation === "remove-shortlist-player";
    if (editingShortlist) {
      setStatus("Saving your shortlist…");
    } else if (
      operation === "negotiate-free-agent" ||
      operation.startsWith("reopen-")
    ) {
      setStatus("Opening contract talks…");
    } else if (
      operation === "cancel-transfer-contract" ||
      operation === "cancel-free-agent-contract"
    ) {
      setStatus("Cancelling contract talks…");
    } else if (
      [
        "renew",
        "offer-transfer-contract",
        "offer-free-agent-contract",
      ].includes(operation)
    ) {
      setStatus("Submitting contract offer…");
    }
    const showResponse = [
      "bid",
      "negotiate-free-agent",
      "offer-transfer-contract",
      "offer-free-agent-contract",
      "renew",
    ].includes(operation);
    const showOfferNotice = (title: string, message: string) =>
      setOfferNotice({ title, message, id: crypto.randomUUID() });
    const previousTransferBudget =
      economy?.finance.transfer_budget_minor_units ?? null;
    try {
      const response = await request<Economy>(
        `/careers/${career.id}/economy/commands`,
        {
          method: "POST",
          body: JSON.stringify({
            ...command,
            operation_id: crypto.randomUUID(),
            expected_version: career.version,
          }),
        },
      );
      setEconomy(response.data);
      setCareer({ ...career, version: career.version + 1 });
      const latestBid = response.data.finance.pending_bids.findLast(
        (bid) => bid.player_key === Number(command.player_key),
      );
      const latestFreeAgent =
        response.data.finance.free_agent_negotiations.findLast(
          (deal) => deal.free_agent_key === command.free_agent_key,
        );
      const contractDecision =
        operation === "offer-transfer-contract"
          ? latestBid
          : operation === "offer-free-agent-contract"
            ? latestFreeAgent
            : undefined;
      if (operation === "bid" && latestBid?.status === "rejected") {
        showOfferNotice(
          "Selling club response",
          bidRejectionMessage(latestBid.rejection_reason),
        );
      } else if (contractDecision?.status === "contract_rejected") {
        showOfferNotice(
          contractDecision.player_name,
          contractOfferResponse(contractDecision.rejection_reason),
        );
      } else if (contractDecision?.status === "completed") {
        showOfferNotice(
          contractDecision.player_name,
          "I've agreed to the contract.",
        );
      } else if (
        operation === "renew" &&
        response.data.finance.last_contract_outcome
      ) {
        const outcome = response.data.finance.last_contract_outcome;
        showOfferNotice(outcome.player_name, outcome.message);
      }
      if (
        operation === "renew" &&
        response.data.finance.last_contract_outcome?.status === "agreed"
      ) {
        await refreshMatchSquad(career.id);
      }
      const signedTransfer =
        operation === "offer-transfer-contract" &&
        latestBid?.status === "completed";
      const signedFreeAgent =
        operation === "offer-free-agent-contract" &&
        latestFreeAgent?.status === "completed";
      const movedSquad = ["move-to-reserves", "move-to-main-squad"].includes(
        operation,
      );
      const releasedPlayer = operation === "release-player";
      const releasedUnder18 =
        releasedPlayer &&
        football?.squad.players.some(
          (player) =>
            player.selection_key === Number(command.player_key) &&
            player.age < 18,
        );
      const changedSquad = movedSquad || releasedPlayer;
      if (releasedUnder18) {
        setLiving((current) =>
          current
            ? {
                ...current,
                youth: {
                  ...current.youth,
                  under_18_count: Math.max(0, current.youth.under_18_count - 1),
                },
              }
            : current,
        );
      }
      let squadRefreshed = true;
      if (
        operation === "accept-offer" ||
        signedTransfer ||
        signedFreeAgent ||
        changedSquad
      ) {
        try {
          const squad = await request<Football["squad"]>(
            `/careers/${career.id}/football/squad`,
          );
          setFootball((current) =>
            current ? { ...current, squad: squad.data } : current,
          );
          const availableKeys = new Set(
            squad.data.players
              .filter((player) => player.availability === "Available")
              .map((player) => player.selection_key),
          );
          const nextStarting = starting.filter((playerKey) =>
            availableKeys.has(playerKey),
          );
          const nextBench = bench.filter((playerKey) =>
            availableKeys.has(playerKey),
          );
          setStarting(nextStarting);
          setBench(nextBench);
          setSelectedPlayer((current) =>
            current !== null && availableKeys.has(current)
              ? current
              : (squad.data.players[0]?.selection_key ?? null),
          );
          localStorage.setItem(
            `gaffer-lineup-${career.id}`,
            JSON.stringify({
              starting: nextStarting,
              bench: nextBench,
              formation,
              mentality,
              tactics: teamTactics,
              individual_tactics: individualTactics,
            }),
          );
        } catch {
          squadRefreshed = false;
        }
      }
      if (movedSquad) {
        setStatus(
          squadRefreshed
            ? operation === "move-to-reserves"
              ? "Player moved to the reserve squad and removed from team selection."
              : "Player moved to the main squad and is now available for team selection."
            : "Squad updated. Reload to refresh the squad list.",
        );
      } else if (releasedPlayer) {
        setStatus(
          squadRefreshed
            ? "Player released. The contract settlement was paid and the player is now a free agent."
            : "Player released. Reload to refresh the squad list.",
        );
      } else if (signedTransfer || signedFreeAgent) {
        setView("squad");
        window.location.hash = `/career/${career.id}/squad`;
        setStatus(
          squadRefreshed
            ? "Contract agreed. The new signing is now in your squad."
            : "Contract agreed. Reload to refresh the squad list.",
        );
      } else if (
        operation === "negotiate-free-agent" ||
        (operation === "bid" && latestBid?.status === "contract_pending")
      ) {
        setMarketSection("negotiations");
        if (operation === "bid") {
          setView("market");
          window.location.hash = `/career/${career.id}/market`;
        }
        setStatus("Terms are agreed. Complete the player's contract talks.");
      } else if (operation === "accept-offer") {
        setStatus(
          squadRefreshed
            ? "Transfer completed. The player has left your squad."
            : "Transfer completed. Reload to refresh the squad list.",
        );
      } else if (
        operation === "reallocate-wage-budget" ||
        operation === "allocate-budget"
      ) {
        const amountMoved = Math.max(
          0,
          (previousTransferBudget ??
            response.data.finance.transfer_budget_minor_units) -
            response.data.finance.transfer_budget_minor_units,
        );
        setStatus(
          operation === "allocate-budget" &&
            command.allocation_direction === "wage-to-transfer"
            ? `Budgets adjusted. The transfer budget is now ${budgetMoney(response.data.finance.transfer_budget_minor_units)}.`
            : `Wage budget adjusted. ${budgetMoney(amountMoved)} moved from transfers; ${budgetMoney(response.data.finance.transfer_budget_minor_units)} remains.`,
        );
      } else if (editingShortlist) {
        setStatus(
          operation === "shortlist-player"
            ? "Player added to your shortlist."
            : "Player removed from your shortlist.",
        );
      } else {
        setStatus("Club records updated and autosaved.");
      }
      return response.data;
    } catch (error) {
      requireSavedStateRefresh(error);
      if (
        error instanceof ApiRequestError &&
        error.status === 409 &&
        ["accept-offer", "reject-offer"].includes(String(command.operation))
      ) {
        try {
          const [latestEconomy, library] = await Promise.all([
            request<Economy>(`/careers/${career.id}/economy`),
            request<{ careers: Career[] }>("/careers"),
          ]);
          setEconomy(latestEconomy.data);
          const latestCareer = library.data.careers.find(
            (candidate) => candidate.id === career.id,
          );
          if (latestCareer) setCareer(latestCareer);
          const message = "OFFER ALREADY RESOLVED";
          setStatus(message);
          onError?.(message);
          return null;
        } catch {
          // Fall through to the original API error when refreshing also fails.
        }
      }
      const message =
        error instanceof ApiRequestError
          ? error.message
          : "The club could not complete that economy instruction.";
      setStatus(message);
      onError?.(message);
      if (showResponse)
        showOfferNotice(
          operation === "bid" ? "Transfer response" : "Contract response",
          message,
        );
      return null;
    } finally {
      processingEconomyCommandRef.current = false;
      setPendingEconomyCommand(null);
    }
  }

  async function continueAfterFinance(destination: "office" | "season-review") {
    if (
      !career ||
      processingLivingCommandRef.current ||
      uncertainWriteRef.current
    )
      return;
    processingLivingCommandRef.current = true;
    setProcessingLivingCommand(true);
    const generation = careerViewGeneration.current;
    let latestLiving = living;
    let latestEconomy = economy;
    try {
      if (!weeklyCapability) throw new Error("Native weekly recovery is unavailable.");
      const id = career.id, hash = window.location.hash;
      const snapshot = await readCareerSnapshot(id, career.version, weeklyCapability.assertCurrent);
      if (generation !== careerViewGeneration.current || !mounted.current || careerRef.current?.id !== id || window.location.hash !== hash) {
        processingLivingCommandRef.current = false;
        if (mounted.current) setProcessingLivingCommand(false);
        return;
      }
      latestLiving = snapshot.living;
      latestEconomy = snapshot.economy;
      setCareer(snapshot.career);
      setFootball(snapshot.football);
      setLiving(latestLiving);
      setEconomy(latestEconomy);
      setCredits(snapshot.credits);
    } catch (error) {
      processingLivingCommandRef.current = false;
      if (mounted.current) {
        setProcessingLivingCommand(false);
        setStatus(error instanceof ApiRequestError ? error.message : "Saved club decisions could not be refreshed. Resume saved weekly accounts for free.");
      }
      return;
    }
    processingLivingCommandRef.current = false;
    setProcessingLivingCommand(false);
    if (
      (latestLiving?.youth.trialists.filter((p) => p.review_pending === true).length ?? 0) > 0 ||
      latestEconomy?.squad_contracts.some((player) => player.is_owned && player.age >= 18 && player.renewal.expired)
    ) {
      setTrialistReviewDestination(destination);
      setMatchDayStage("trialists");
      setStatus(
        "Contract renewals and academy reviews are ready in Club Decisions.",
      );
      return;
    }
    if (destination === "office") finishMatchReview();
    else setMatchDayStage(destination);
  }

  async function resumeNativeReview(item: Career, hash: string, generation: number) {
    const live = () => mounted.current && generation === careerViewGeneration.current && window.location.hash === hash && (!careerRef.current || careerRef.current.id === item.id);
    if (!reviewCapability) throw new Error("Native offer review recovery is unavailable.");
    const result = await reviewCapability.resume(item.id);
    if (!live()) return;
    await refreshNativeStages(item.id, live);
    if (!live()) return;
    const snapshot = await readCareerSnapshot(item.id, result.resultingVersion, reviewCapability.assertCurrent);
    if (!live()) return;
    const offers = snapshot.economy.incoming_offers;
    const pending = offers.filter((offer) => offer.status === "pending");
    let previousIndex = -1;
    if (pending.length !== result.review.pending_offer_count || offers.some((offer) => "reviewed" in offer && typeof offer.reviewed !== "boolean") || pending.some((offer) => offer.reviewed !== true)) throw new ApiRequestError(409, "Saved inbox changed. Resume saved offer review again for free.");
    for (const row of result.review.reviewed_offers) {
      const index = offers.findIndex((offer) => offer.offer_key === row.offer_key);
      const offer = offers[index];
      if (index <= previousIndex || !offer || offer.selection_key !== row.selection_key || offer.club_name !== row.club_name || offer.amount_minor_units !== row.amount_minor_units || offer.status !== "pending" || offer.reviewed !== true) throw new ApiRequestError(409, "Saved inbox attribution changed. Resume saved offer review again for free.");
      previousIndex = index;
    }
    setCareer(snapshot.career); setFootball(snapshot.football); setEconomy(snapshot.economy); setLiving(snapshot.living); setCredits(snapshot.credits);
    setReviewResult(result.review); setReviewRecoveryCareer(null); setDecisionResult(null); setWeeklyFinanceReport(null); setReport(null); setSavedMatchSummary(null); setMatchInProgress(false); setMatchDayStage("none"); setPostMatchAccountsProcessed(true); setView("dashboard");
    window.location.hash = `/career/${item.id}/dashboard`;
    setStatus("Offers kept open · review saved. No offers accepted or rejected.");
  }
  async function recoverNativeReview(action: "status" | "check" | "continue" | "resume" | "begin") {
    const item = action === "begin" ? career : reviewRecoveryCareer ?? career;
    if (!item || !reviewCapability || reviewBusyRef.current || decisionBusyRef.current || matchBusy.current || processingEconomyCommandRef.current || processingLivingCommandRef.current || processingWeeklyFinancesRef.current) return;
    const hash = window.location.hash, generation = careerViewGeneration.current;
    const live = () => mounted.current && generation === careerViewGeneration.current && window.location.hash === hash && (!careerRef.current || careerRef.current.id === item.id);
    if (action === "begin" && (!economy || nativeReview?.phase !== "due" || !reviewInboxValid(economy))) return;
    reviewBusyRef.current = true; setReviewBusy(true); setReviewRecoveryCareer(item); setReviewResult(null);
    try {
      if (action === "status") { await refreshNativeStages(item.id, live); return; }
      selectRecoveryFamily("review");
      if (action === "resume") await resumeNativeReview(item, hash, generation);
      else {
        const state = action === "begin" ? await reviewCapability.begin(item.id, item.version) : action === "continue" ? await reviewCapability.confirm(item.id) : await reviewCapability.check(item.id);
        if (!live()) return;
        setNativeReview(state);
        if ((action === "begin" || action === "continue") && state.phase === "confirmed" && state.canResume) await resumeNativeReview(item, hash, generation);
        else setStatus("Check the saved offer review before continuing. No review will be resubmitted.");
      }
    } catch (error) {
      if (!live()) return;
      setStatus(error instanceof ApiRequestError ? error.message : "The offer review could not be verified. Use saved review recovery.");
      try { await refreshNativeStages(item.id, live); } catch { /* No retry or fallback mutation. */ }
    } finally { reviewBusyRef.current = false; if (mounted.current) setReviewBusy(false); }
  }
  function reviewInboxValid(value: Economy) {
    if (!Array.isArray(value.incoming_offers) || value.incoming_offers.some((offer) => !offer || typeof offer !== "object" || "reviewed" in offer && typeof offer.reviewed !== "boolean")) return false;
    const allPending = value.incoming_offers.filter((offer) => offer.status === "pending");
    const pending = allPending.filter((offer) => offer.reviewed !== true);
    return pending.length >= 1 && pending.length <= 10 && new Set(allPending.map((offer) => offer.offer_key)).size === allPending.length && allPending.every((offer) => typeof offer.offer_key === "string" && /^[A-Za-z0-9._-]{1,50}$/.test(offer.offer_key) && Number.isSafeInteger(offer.selection_key) && offer.selection_key >= 0 && Number.isSafeInteger(offer.amount_minor_units) && offer.amount_minor_units >= 1 && typeof offer.club_name === "string" && new TextEncoder().encode(offer.club_name).length >= 1 && new TextEncoder().encode(offer.club_name).length <= 4096);
  }

  async function resumeNativeWeekly(item: Career, hash: string) {
    const generation = careerViewGeneration.current;
    const live = () => generation === careerViewGeneration.current && mounted.current && window.location.hash === hash && (!careerRef.current || careerRef.current.id === item.id);
    if (!weeklyCapability || activeRecoveryFamilyRef.current === "review" || activeRecoveryFamilyRef.current === "decision" || activeRecoveryFamilyRef.current === "match") throw new Error("Use saved decision recovery for the latest stage.");
    const result = await weeklyCapability.resume(item.id);
    if (!live()) return;
    await refreshNativeStages(item.id, live);
    if (!live()) return;
    const snapshot = await readCareerSnapshot(item.id, result.resultingVersion, weeklyCapability.assertCurrent);
    if (!live()) return;
    setCareer(snapshot.career);
    setFootball(snapshot.football);
    setEconomy(snapshot.economy);
    setLiving(snapshot.living);
    setCredits(snapshot.credits);
    setWeeklyFinanceReport(mapWeeklyFinanceReport(result.accounts));
    setPostMatchAccountsProcessed(true);
    setWeeklyRecoveryCareer(null);
    setSavedMatchSummary(null);
    setMatchInProgress(false);
    setMatchDayStage("finance");
    setView("report");
    window.location.hash = `/career/${item.id}/report`;
    setStatus("Weekly accounts processed and autosaved.");
  }
  async function recoverNativeWeekly(action: "status" | "check" | "continue" | "resume") {
    const item = weeklyRecoveryCareer ?? career;
    if (!item || !weeklyCapability || processingWeeklyFinancesRef.current) return;
    const hash = window.location.hash;
    const generation = careerViewGeneration.current;
    const live = () => generation === careerViewGeneration.current && mounted.current && window.location.hash === hash && (!careerRef.current || careerRef.current.id === item.id);
    processingWeeklyFinancesRef.current = true;
    setProcessingWeeklyFinances(true);
    try {
      if (action === "status") { await refreshNativeStages(item.id, live); return; }
      if (action === "resume") await resumeNativeWeekly(item, hash);
      else if (action === "continue") {
        const state = await weeklyCapability.confirm(item.id);
        if (!live()) return;
        setNativeWeekly(state);
        if (state.canResume) await resumeNativeWeekly(item, hash);
      } else {
        setNativeWeekly(null);
        const state = await weeklyCapability[action](item.id);
        if (!live()) return;
        setNativeWeekly(state);
        setStatus(state.canContinue ? "Saved weekly accounts verified. Continue when ready." : "Weekly accounts status refreshed.");
      }
    } catch (error) {
      if (!live()) return;
      setStatus(error instanceof ApiRequestError ? error.message : "Saved weekly reads are unavailable. Resume saved weekly accounts for free.");
      try { await refreshNativeStages(item.id, live); } catch { /* Keep recovery unavailable; never resend. */ }
    } finally { processingWeeklyFinancesRef.current = false; if (mounted.current) setProcessingWeeklyFinances(false); }
  }
  async function processWeeklyFinances(_destination: "finance" | "dismissal-office" | "office" = "finance") {
    if (!career || !weeklyCapability || reviewBusyRef.current || activeRecoveryFamilyRef.current === "review" && !reviewResult || processingWeeklyFinancesRef.current || uncertainWriteRef.current) return;
    const item = career, hash = window.location.hash;
    const generation = careerViewGeneration.current;
    const live = () => generation === careerViewGeneration.current && mounted.current && careerRef.current?.id === item.id && window.location.hash === hash;
    processingWeeklyFinancesRef.current = true;
    setProcessingWeeklyFinances(true);
    setStatus("Processing the week's club accounts…");
    try {
      const stages = await refreshNativeStages(item.id, live);
      const state = stages.weekly;
      if (!state) throw new Error("Weekly status is unavailable.");
      if (!live()) return;
      setNativeWeekly(state);
      if (state.phase !== "due") {
        setStatus("Use saved weekly accounts recovery. No new weekly accounts were submitted.");
        return;
      }
      setNativeWeekly(null);
      selectRecoveryFamily("weekly");
      const begun = await weeklyCapability.begin(item.id, item.version);
      if (!live()) return;
      setNativeWeekly(begun);
      if (begun.phase === "confirmed" && begun.canResume) await resumeNativeWeekly(item, hash);
      else setStatus("The weekly outcome is unresolved. Check saved weekly accounts before continuing.");
    } catch (error) {
      if (!live()) return;
      setStatus(error instanceof ApiRequestError ? error.message : "Weekly accounts could not be verified. Check saved weekly accounts before continuing.");
      try { await refreshNativeStages(item.id, live); } catch { /* No fallback mutation. */ }
    } finally { processingWeeklyFinancesRef.current = false; if (mounted.current) setProcessingWeeklyFinances(false); }
  }

  async function livingCommand(
    command: Record<string, unknown>,
    onCompleted?: (updatedLiving: LivingCareer) => void,
  ) {
    if (decisionCapability && ["sign-trialist", "retain-trialist", "release-trialist"].includes(String(command.operation))) {
      const snapshot = await submitNativeDecision({ decisionAction: command.operation, trialist_key: command.trialist_key } as ClubDecisionInput);
      if (snapshot) onCompleted?.(snapshot.living);
      return;
    }
    if (
      !career ||
      processingLivingCommandRef.current ||
      processingEconomyCommandRef.current ||
      uncertainWriteRef.current
    )
      return;
    processingLivingCommandRef.current = true;
    setProcessingLivingCommand(true);
    const trainingWeek =
      command.operation === "advance-preseason-week"
        ? continueLabel("preseason-week", living?.close_season_week)
        : null;
    setProcessingPreseasonWeek(trainingWeek);
    setStatus(
      trainingWeek
        ? `Saving ${trainingWeek.toLowerCase()}…`
        : "Advancing the living football world…",
    );
    try {
      const response = await request<LivingCareer>(
        `/careers/${career.id}/living-career/commands`,
        {
          method: "POST",
          body: JSON.stringify({
            ...command,
            operation_id: crypto.randomUUID(),
            expected_version: career.version,
          }),
        },
      );
      setLiving(response.data);
      if (
        command.operation === "apply-job" &&
        !response.data.job_search.offer
      ) {
        setOfferNotice({
          title: "Job application",
          message:
            response.data.job_search.last_outcome ??
            `${String(command.club_name)} are not interested.`,
          id: crypto.randomUUID(),
        });
      }
      if (command.operation === "sign-trialist") {
        try {
          const [squad, updatedEconomy] = await Promise.all([
            request<Football["squad"]>(`/careers/${career.id}/football/squad`),
            request<Economy>(`/careers/${career.id}/economy`),
          ]);
          setEconomy(updatedEconomy.data);
          setFootball((current) =>
            current ? { ...current, squad: squad.data } : current,
          );
        } catch {
          // The signed player is persisted; the squad will refresh on navigation.
        }
      }
      const updatedCareer = {
        ...career,
        club_name: response.data.manager.club_name ?? career.club_name,
        version: career.version + 1,
        season: response.data.season,
        game_week: response.data.week,
      };
      const appointedClub = response.data.manager.club_name;
      const changedClub = managerChangedClub(
        football?.club.name,
        response.data.manager,
      );
      if (changedClub) {
        sessionStorage.removeItem(`gaffer-live-match-${career.id}`);
        localStorage.removeItem(`gaffer-lineup-${career.id}`);
      }
      setCareer(updatedCareer);
      if (changedClub && appointedClub) {
        await openCareer(updatedCareer);
      }
      if (command.operation === "advance-unemployed-week") {
        await openCareer(updatedCareer);
        setLivingSection("manager");
      }
      if (command.operation === "advance-preseason-week") {
        if (!(await openCareer(updatedCareer, true))) {
          setStatus(
            "Training week saved. Refresh your saved career before continuing.",
          );
          requireSavedStateRefresh(new Error("Preseason refresh failed"));
          return;
        }
        if (response.data.stage === "pre-season") {
          if (response.data.expired_contracts.length > 0) {
            setMarketSection("contracts");
            setView("market");
            window.location.hash = `/career/${career.id}/market`;
            setStatus(
              "Expired contracts require a decision before the new season briefing.",
            );
          } else {
            setMatchDayStage("none");
            setView("team");
            window.location.hash = `/career/${career.id}/team`;
            setStatus(
              "Pre-season programme complete · prepare for friendly fixture 1.",
            );
          }
        }
      }
      if (
        command.operation !== "advance-preseason-week" ||
        response.data.stage !== "pre-season"
      ) {
        setStatus(
          trainingWeek
            ? `${trainingWeek} complete and autosaved.`
            : "Career world updated and autosaved.",
        );
      }
      onCompleted?.(response.data);
    } catch (error) {
      requireSavedStateRefresh(error);
      if (
        command.operation === "respond-job-offer" &&
        error instanceof ApiRequestError &&
        error.status === 409
      ) {
        await restoreSavedOffice();
        return;
      }

      if (
        command.operation === "respond-approach" &&
        error instanceof ApiRequestError &&
        error.status === 409
      ) {
        try {
          const [latestLiving, library] = await Promise.all([
            request<LivingCareer>(`/careers/${career.id}/living-career`),
            request<{ careers: Career[] }>("/careers"),
          ]);
          const latestCareer = library.data.careers.find(
            (candidate) => candidate.id === career.id,
          );
          if (
            latestCareer &&
            managerChangedClub(football?.club.name, latestLiving.data.manager)
          ) {
            sessionStorage.removeItem(`gaffer-live-match-${career.id}`);
            localStorage.removeItem(`gaffer-lineup-${career.id}`);
            await openCareer(latestCareer);
            setCareerAttention(null);
            setStatus("Appointment confirmed and new club records loaded.");
            return;
          }
          const approachId = String(command.approach_id ?? "");
          const approachClub = String(command.approach_club_name ?? "");
          const declineStillPending =
            command.accept === false &&
            latestLiving.data.job_search.approaches.some(
              (approach) =>
                (approach.approach_id === approachId ||
                  approach.club_name === approachClub) &&
                approach.status === "pending",
            );
          if (declineStillPending && latestCareer) {
            try {
              const retried = await request<LivingCareer>(
                `/careers/${career.id}/living-career/commands`,
                {
                  method: "POST",
                  body: JSON.stringify({
                    ...command,
                    operation_id: crypto.randomUUID(),
                    expected_version: latestCareer.version,
                  }),
                },
              );
              setLiving(retried.data);
              setCareer({ ...latestCareer, version: latestCareer.version + 1 });
              setCareerAttention(null);
              setStatus("Approach declined.");
              return;
            } catch {
              latestLiving.data = {
                ...latestLiving.data,
                job_search: {
                  ...latestLiving.data.job_search,
                  approaches: latestLiving.data.job_search.approaches.filter(
                    (approach) =>
                      approach.approach_id !== approachId &&
                      approach.club_name !== approachClub,
                  ),
                },
              };
            }
          }
          setLiving(latestLiving.data);
          if (latestCareer) setCareer(latestCareer);
          setCareerAttention(null);
          setStatus(
            command.accept === false
              ? "Approach declined."
              : "That approach has already closed. The career has moved on to the next step.",
          );
          return;
        } catch {
          // Fall through to the standard retry message if recovery also fails.
        }
      }
      setStatus(
        error instanceof ApiRequestError
          ? error.message
          : "The board could not complete that career instruction.",
      );
    } finally {
      processingLivingCommandRef.current = false;
      setProcessingLivingCommand(false);
      setProcessingPreseasonWeek(null);
    }
  }

  async function updateLiveMatchManagement(
    command: LiveManagementCommand,
  ): Promise<LiveManagementUpdate> {
    const currentCareer = careerRef.current;
    if (!currentCareer) {
      throw new Error("Load the career before changing the live team.");
    }
    const response = await request<LiveManagementUpdate>(
      `/careers/${currentCareer.id}/matches/live-management`,
      {
        method: "POST",
        body: JSON.stringify({
          ...command,
          operation_id: crypto.randomUUID(),
          expected_version: currentCareer.version,
        }),
      },
    );
    const updatedCareer = {
      ...currentCareer,
      version: response.data.version,
    };
    careerRef.current = updatedCareer;
    setCareer(updatedCareer);

    return response.data;
  }

  function enterManagerOfficeAfterAppointment() {
    if (!appointmentAnnouncement || !career) return;
    void livingCommand(
      {
        operation: "acknowledge-appointment",
        appointment_id: appointmentAnnouncement.appointment_id,
      },
      () => {
        setAppointmentAnnouncement(null);
        setMatchDayStage("none");
        setView("dashboard");
        window.location.hash = `/career/${career.id}/dashboard`;
        setStatus("Appointment confirmed · the manager office is open.");
      },
    );
  }

  function assignStarter(player: Player, slotIndex: number) {
    const issue = starterPlacementIssue(
      player,
      formationSlots(formation)[slotIndex]?.role ?? "",
    );
    if (issue) {
      setStatus(issue);
      return;
    }
    setStarting((current) =>
      assignPlayerToSlot(current, player.selection_key, slotIndex),
    );
    setBench((current) =>
      benchAfterStarterAssignment(
        football?.squad.players ?? [],
        starting,
        current,
        player.selection_key,
        slotIndex,
      ),
    );
  }

  function applyRecoveryPlan(plan: RecoveryPlan) {
    if (!career || !football || living?.manager.status !== "employed")
      return false;
    const issues = lineupIssues(
      football.squad.players,
      plan.starting,
      plan.bench,
      plan.formation,
    );
    if (issues.length) {
      setStatus(issues.join(" "));
      return false;
    }
    const draft = recoveryPlanDraft(plan);
    localStorage.setItem(`gaffer-lineup-${career.id}`, JSON.stringify(draft));
    setStarting(draft.starting);
    setBench(draft.bench);
    setFormation(draft.formation);
    setTeamTactics(draft.tactics);
    setMentality(draft.mentality);
    setIndividualTactics({});
    setStatus(
      `${plan.title} applied and saved as your team draft. Review it in Team before the next match.`,
    );
    return true;
  }

  function autoSelectTeam() {
    if (!football) return;
    const eligiblePlayers = football.squad.players.filter(
      (player) => player.availability === "Available",
    );
    const selection = autoSelectLineup(eligiblePlayers, formation);
    setStarting(selection);
    setBench(autoSelectBench(eligiblePlayers, selection));
    const selectedCount = selection.filter(
      (playerKey) => playerKey >= 0,
    ).length;
    setStatus(
      selectedCount === 11
        ? "Best available team and balanced five-player bench selected."
        : `There are only ${selectedCount} available players for the starting team.`,
    );
  }

  function saveDraft() {
    if (!career) return;
    localStorage.setItem(
      `gaffer-lineup-${career.id}`,
      JSON.stringify({
        starting,
        bench,
        formation,
        mentality,
        tactics: teamTactics,
        individual_tactics: individualTactics,
      }),
    );
    setStatus("Team draft saved on this device.");
  }

  function toggleSubstitute(player: Player) {
    if (player.availability !== "Available") {
      setStatus(
        `${player.name} is ${player.availability.toLowerCase()} and cannot be selected.`,
      );
      return;
    }
    if (starting.includes(player.selection_key)) {
      if (bench.length >= 5) {
        setStatus("All five substitute slots are occupied.");
        return;
      }
      setStarting((current) =>
        clearPlayerFromLineupSlot(current, player.selection_key),
      );
      setBench((current) => [...current, player.selection_key]);
      setStatus(
        `${player.name} moved to the substitutes. Select a replacement for the empty position.`,
      );
      return;
    }
    setBench((current) => {
      if (current.includes(player.selection_key)) {
        setStatus(`${player.name} removed from the substitutes.`);
        return current.filter((key) => key !== player.selection_key);
      }
      if (current.length >= 5) {
        setStatus("All five substitute slots are occupied.");
        return current;
      }
      setStatus(`${player.name} added to the substitutes.`);
      return [...current, player.selection_key];
    });
  }

  function assignSubstitute(player: Player, slotIndex: number) {
    if (player.availability !== "Available") {
      setStatus(
        `${player.name} is ${player.availability.toLowerCase()} and cannot be selected.`,
      );
      return;
    }
    const selection = assignPlayerToBenchSlot(
      starting,
      bench,
      player.selection_key,
      slotIndex,
    );
    setStarting(selection.starting);
    setBench(selection.bench);
    setStatus(`${player.name} assigned to substitute slot ${slotIndex + 1}.`);
  }

  function matchViewCurrent(id: number, hash: string, generation: number) {
    return generation === careerViewGeneration.current && mounted.current && careerRef.current?.id === id && window.location.hash === hash;
  }
  function applyNativeFullMatch(match: MatchReport, career: Career) {
    if (!isPlayableMatchReport(match)) throw new Error("The match report is incomplete.");
    setReport(match);
    setPostMatchAccountsProcessed(false);
    const instantResult = match.playback_mode === "instant";
    setMatchDayStage(instantResult ? "newspaper" : "lineups");
    setMatchInProgress(!instantResult);
    try { sessionStorage.setItem(`gaffer-live-match-${career.id}`, JSON.stringify(match)); } catch { /* In-memory original report remains available. */ }
    setView("report");
    window.location.hash = `/career/${career.id}/report`;
    setStatus(instantResult ? "Full time · match result saved." : "Match in progress · club navigation locked");
  }
  async function resumeNativeMatch(id: number, hash: string) {
    const generation = careerViewGeneration.current;
    if (!matchCapability || activeRecoveryFamilyRef.current === "review" && !reviewResult || activeRecoveryFamilyRef.current === "decision" || (activeRecoveryFamilyRef.current === "weekly" && nativeWeekly?.phase !== "due")) throw new Error("Use weekly accounts recovery for the latest saved stage.");
    const result = await matchCapability.resume(id);
    if (!matchViewCurrent(id, hash, generation)) return;
    const stages = await refreshNativeStages(id, () => matchViewCurrent(id, hash, generation));
    if (!matchViewCurrent(id, hash, generation)) return;
    const snapshot = await readCareerSnapshot(id, result.resultingVersion, matchCapability.assertCurrent);
    if (!matchViewCurrent(id, hash, generation)) return;
    if (stages.weekly?.phase === "due") selectRecoveryFamily("weekly");
    setPostMatchAccountsProcessed(false);
    setCareer(snapshot.career);
    setFootball(snapshot.football);
    setEconomy(snapshot.economy);
    setLiving(snapshot.living);
    setCredits(snapshot.credits);
    if (result.presentation === "full") {
      setSavedMatchSummary(null);
      applyNativeFullMatch(result.match as MatchReport, snapshot.career);
    } else {
      setReport(null);
      setMatchInProgress(false);
      setMatchDayStage("none");
      setSavedMatchSummary(result.summary);
      setStatus("Saved match summary · the original highlight replay is unavailable.");
    }
  }
  async function recoverNativeMatch(action: "status" | "check" | "continue" | "resume") {
    const generation = careerViewGeneration.current;
    if (!matchCapability || !career || matchBusy.current) return;
    const id = career.id, hash = window.location.hash;
    matchBusy.current = true;
    setProcessingMatchSubmission(true);
    try {
      if (action === "status") { await refreshNativeStages(id, () => matchViewCurrent(id, hash, generation)); return; }
      if (action === "resume") await resumeNativeMatch(id, hash);
      else if (action === "continue") {
        const state = await matchCapability.confirm(id);
        if (!matchViewCurrent(id, hash, generation)) return;
        setNativeMatch(state);
        if (state.canResume) await resumeNativeMatch(id, hash);
      } else {
        setNativeMatch(null);
        const state = await matchCapability[action](id);
        if (!matchViewCurrent(id, hash, generation)) return;
        setNativeMatch(state);
        setStatus(state.canContinue ? "Saved match verified. View saved result when ready." : "Saved match status refreshed.");
      }
    } catch (error) {
      if (!matchViewCurrent(id, hash, generation)) return;
      setStatus(error instanceof ApiRequestError ? error.message : "Saved match reads are unavailable. Retry Resume saved match for free.");
      try { await refreshNativeStages(id, () => matchViewCurrent(id, hash, generation)); } catch { /* Keep recovery unavailable; never resend. */ }
    } finally { matchBusy.current = false; if (mounted.current) setProcessingMatchSubmission(false); }
  }

  async function playNextMatch(kickOff = false, simulateNeutral = false) {
    const actionGeneration = careerViewGeneration.current;
    const actionHash = window.location.hash;
    const actionCareerID = career?.id;
    if (uncertainWriteRef.current) return;
    if (
      processingLivingCommandRef.current ||
      processingEconomyCommandRef.current
    )
      return;
    if (!career || !football) return;
    if (summerTraining) {
      setStatus(
        "Complete summer preseason training before playing a friendly.",
      );
      return;
    }
    let matchSquad = football.squad;
    try {
      const latestSquad = await request<Football["squad"]>(
        `/careers/${career.id}/football/squad`,
      );
      if (!actionCareerID || !matchViewCurrent(actionCareerID, actionHash, actionGeneration)) return;
      matchSquad = latestSquad.data;
      setFootball((current) =>
        current ? { ...current, squad: latestSquad.data } : current,
      );
    } catch {
      // Laravel validates the submitted squad again if this refresh is delayed.
    }
    if (!actionCareerID || !matchViewCurrent(actionCareerID, actionHash, actionGeneration)) return;
    const next = nextClubFixture(football.fixtures, football.club.name);
    if (!next) {
      setStatus("There is no unplayed club fixture.");
      return;
    }
    if (reviewBusyRef.current || activeRecoveryFamilyRef.current === "review" && !reviewResult) {
      setStatus("Resolve the saved offer review before preparing another match.");
      return;
    }
    if (matchCapability && next.fixture_index === -1 && (!economy || economy.incoming_offers.some((offer) => offer.status === "pending" && offer.reviewed !== true))) {
      setStatus("Transfer inbox review is unavailable in this build. Review all pending offers before preparing the fourth friendly.");
      return;
    }
    const neutralFinal =
      next.watchable_final === true &&
      ![next.home_club, next.away_club].includes(football.club.name);
    const neutralSelection = autoSelectLineup(matchSquad.players, formation);
    const submittedStarting = neutralFinal
      ? neutralSelection.every((playerKey) => playerKey >= 0)
        ? neutralSelection
        : matchSquad.players.slice(0, 11).map((player) => player.selection_key)
      : starting;
    const submittedBench = neutralFinal
      ? autoSelectBench(matchSquad.players, submittedStarting)
      : bench;
    const issues = lineupIssues(matchSquad.players, starting, bench, formation);
    if (!neutralFinal && issues.length > 0) {
      setStatus(issues.join(" "));
      navigate("team");
      return;
    }
    if (!kickOff) {
      const seasonLaunchKey = `gaffer-season-launch-${career.id}-${career.season}`;
      if (
        next.competition === "Pre-season friendly" &&
        next.round === 1 &&
        localStorage.getItem(seasonLaunchKey) !== "seen"
      ) {
        setMatchDayStage("season-launch");
        navigate("team");
        return;
      }
      setMatchDayStage("preview");
      navigate("team");
      return;
    }
    if (processingMatchSubmissionRef.current) return;
    processingMatchSubmissionRef.current = true;
    setProcessingMatchSubmission(true);
    setStatus("Confirming the teams and preparing the match…");
    try {
      if (!matchCapability || !(next.fixture_index === -4 && next.round === 1 || next.fixture_index === -3 && next.round === 2 || next.fixture_index === -2 && next.round === 3 || next.fixture_index === -1 && next.round === 4) || simulateNeutral || nativeMatch?.phase !== "empty" || matchBusy.current) throw new ApiRequestError(403, "Only the first four friendlies are available through native match recovery. Resolve any saved match before starting another.");
      matchBusy.current = true;
      setNativeMatch(null);
      setReport(null);
      setSavedMatchSummary(null);
      selectRecoveryFamily("match");
      setDecisionResult(null);
      setReviewResult(null);
      setWeeklyFinanceReport(null);
      const begin = next.fixture_index === -1 ? matchCapability.beginFourth : next.fixture_index === -2 ? matchCapability.beginThird : next.fixture_index === -3 ? matchCapability.beginNext : matchCapability.begin;
      const state = await begin(career.id, {
        expected_version: career.version, starting: submittedStarting, bench: submittedBench, formation,
        mentality, tactics: teamTactics, individual_tactics: individualTactics,
        playback_mode: playbackMode as FirstFriendlySelection["playback_mode"],
      });
      if (!matchViewCurrent(career.id, actionHash, actionGeneration)) return;
      setNativeMatch(state);
      if (state.phase === "confirmed" && state.canResume) await resumeNativeMatch(career.id, actionHash);
      else setStatus("The match outcome is unresolved. Check saved match before continuing.");
    } catch (error) {
      if (!matchViewCurrent(career.id, actionHash, actionGeneration)) return;
      setStatus(error instanceof ApiRequestError ? error.message : "The match could not be verified. Check saved match before continuing.");
      if (matchCapability) {
        try { await refreshNativeStages(career.id, () => matchViewCurrent(career.id, actionHash, actionGeneration)); } catch { /* No fallback mutation. */ }
      }
    } finally {
      matchBusy.current = false;
      processingMatchSubmissionRef.current = false;
      if (mounted.current) setProcessingMatchSubmission(false);
    }
  }

  const nextFixture = useMemo(
    () =>
      football
        ? nextClubFixture(football.fixtures, football.club.name)
        : undefined,
    [football],
  );
  const summerTraining = ["close-season", "preseason-weeks"].includes(
    living?.stage ?? "",
  );
  const continueStep = useMemo<ContinueStep>(
    () =>
      matchCapability && nativeMatch?.phase === "empty" && (!loadCapability || nativeLoad !== null && nativeLoad.careerID === career?.id && ["confirmed", "consumed"].includes(nativeLoad.phase))
        && (!weeklyCapability || nativeWeekly?.phase === "empty" || nativeWeekly?.phase === "confirmed" && weeklyFinanceReport !== null)
        && (!decisionCapability || nativeDecision?.phase === "empty" || nativeDecision?.phase === "confirmed" && decisionResult !== null)
        && !summerTraining && living?.manager.status !== "unemployed"
        && economy?.squad_contracts.every((p) => !p.is_owned || p.age < 18 || !p.renewal.expired)
        && living?.youth.trialists.every((p) => p.review_pending !== true)
        && (nextFixture?.fixture_index !== -1 || !economy?.incoming_offers.some((offer) => offer.status === "pending" && offer.reviewed !== true))
        && (nextFixture?.fixture_index === -4 && nextFixture.round === 1 || nextFixture?.fixture_index === -3 && nextFixture.round === 2 || nextFixture?.fixture_index === -2 && nextFixture.round === 3 || nextFixture?.fixture_index === -1 && nextFixture.round === 4)
        ? "next-match"
        : nextCareerStep({
        pendingOffers:
          economy?.incoming_offers.filter(
            (offer) => offer.status === "pending" && (nextFixture?.fixture_index === -1 ? offer.reviewed !== true : !offer.reviewed),
          ).length ?? 0,
        pendingContracts:
          economy?.finance.pending_bids.filter(
            (bid) => bid.status === "contract_pending",
          ).length ?? 0,
        pendingRenewals:
          economy?.squad_contracts.filter((player) => player.is_owned && player.age >= 18 && player.renewal.expired)
            .length ?? 0,
        pendingTrialistReviews: living?.youth.trialists.filter((p) => p.review_pending === true).length ?? 0,
        hasJobOffer: Boolean(living?.job_search.offer),
        pendingApproaches:
          living?.job_search.approaches.filter(
            (approach) => approach.status === "pending",
          ).length ?? 0,
        hasFixture: nextFixture !== undefined,
        unemployed: living?.manager.status === "unemployed",
        closeSeason: summerTraining,
      }),
    [economy, living, nextFixture, summerTraining, matchCapability, nativeMatch?.phase, loadCapability, nativeLoad, career?.id, weeklyCapability, nativeWeekly?.phase, decisionCapability, nativeDecision?.phase, decisionResult, weeklyFinanceReport],
  );

  function continueCareer() {
    if (matchInProgress) return;
    if (continueStep === "transfer-offers") {
      setMarketSection("offers");
      navigate("market");
      return;
    }
    if (continueStep === "contract-talks") {
      setMarketSection("negotiations");
      navigate("market");
      return;
    }
    if (continueStep === "routine-decisions") {
      navigate("decisions");
      setStatus("Review renewals and academy decisions together.");
      return;
    }
    if (continueStep === "job-offer") return;
    if (continueStep === "job-approach") {
      setLivingSection("manager");
      setCareerAttention("approach");
      navigate("career");
      setStatus("Job approach opened. Review the offer and respond.");
      return;
    }
    if (continueStep === "unemployed-week") {
      setLivingSection("manager");
      setView("dashboard");
      if (career) window.location.hash = `/career/${career.id}/dashboard`;
      void livingCommand({ operation: "advance-unemployed-week" });
      return;
    }
    if (continueStep === "preseason-week") {
      void livingCommand({ operation: "advance-preseason-week" });
      return;
    }
    if (continueStep === "next-match") {
      const neutralFinal =
        nextFixture?.watchable_final === true &&
        ![nextFixture.home_club, nextFixture.away_club].includes(
          football?.club.name ?? "",
        );
      if (neutralFinal) {
        void playNextMatch();
        return;
      }
      if (view === "team") {
        void playNextMatch();
      } else {
        navigate("team");
      }
      return;
    }
    navigate("career");
  }

  async function refreshMatchSquad(careerId: number) {
    if (matchCapability) return; // Native results already hydrate the coherent seven-projection snapshot.
    try {
      const { data: squad } = await request<Football["squad"]>(
        `/careers/${careerId}/football/squad`,
      );
      if (mounted.current && careerRef.current?.id === careerId && footballRef.current?.club.name === squad.club_name) {
        setFootball((current) => (current ? { ...current, squad } : current));
      }
    } catch {
      // The saved result is still available if the squad refresh fails.
    }
  }
  const continueActionLabel =
    continueStep === "next-match" && view === "team"
      ? "Play next match"
      : continueLabel(continueStep, living?.close_season_week);
  const selected =
    football?.squad.players.find(
      (player) => player.selection_key === selectedPlayer,
    ) ?? null;
  const filteredPlayers = orderSquad(
    football?.squad.players.filter((player) =>
      matchesSquadFilter(player.position, playerFilter),
    ) ?? [],
  );
  const appClass = [
    "retro-app",
    largeText && "large-text",
    reducedMotion && "reduce-motion",
  ]
    .filter(Boolean)
    .join(" ");

  const reviewRecoveryPanel = reviewCapability && activeRecoveryFamily === "review" && !reviewResult && (career || reviewRecoveryCareer) && <section className="window" aria-label="Saved offer review recovery">
    <p>Resolve the latest saved inbox review before older financial or match outcomes.</p>
    <button disabled={reviewBusy} onClick={() => void recoverNativeReview("status")}>Refresh offer review status</button>
    {nativeReview?.canCheckReceipt && <button disabled={reviewBusy} onClick={() => void recoverNativeReview("check")}>Check saved offer review</button>}
    {nativeReview?.canContinue && <button disabled={reviewBusy} onClick={() => void recoverNativeReview("continue")}>Continue saved offer review</button>}
    {nativeReview?.canResume && <button disabled={reviewBusy} onClick={() => void recoverNativeReview("resume")}>Resume saved offer review</button>}
  </section>;

  const decisionRecoveryPanel = decisionCapability && (career || decisionRecoveryCareer) && !decisionResult && (decisionOwnsStage || decisionBusy || nativeDecision === null) && <section className="window" aria-label="Saved decision recovery">
    <p>Use the latest saved Club Decision before an older weekly or match result.</p>
    <button disabled={decisionBusy} onClick={() => void recoverNativeDecision("status")}>Refresh decision status</button>
    {nativeDecision?.canCheckReceipt && <button disabled={decisionBusy} onClick={() => void recoverNativeDecision("check")}>Check saved decision</button>}
    {nativeDecision?.canContinue && <button disabled={decisionBusy} onClick={() => void recoverNativeDecision("continue")}>Continue saved decision</button>}
    {nativeDecision?.canResume && <button disabled={decisionBusy} onClick={() => void recoverNativeDecision("resume")}>Resume saved decision</button>}
  </section>;

  const weeklyRecoveryPanel = activeRecoveryFamily === "weekly" && weeklyCapability && (career || weeklyRecoveryCareer) && nativeWeekly?.phase !== "empty" && !weeklyFinanceReport && !(nativeWeekly?.phase === "due" && report) && (
    <section className="window" aria-label="Saved weekly accounts recovery">
      <p>Continue the saved weekly accounts before returning to an older match result.</p>
      <button disabled={processingWeeklyFinances} onClick={() => void recoverNativeWeekly("status")}>Refresh weekly accounts status</button>
      {nativeWeekly?.phase === "due" && career && <button disabled={processingWeeklyFinances} onClick={() => void processWeeklyFinances()}>Process weekly accounts</button>}
      {nativeWeekly?.canCheckReceipt && <button disabled={processingWeeklyFinances} onClick={() => void recoverNativeWeekly("check")}>Check saved weekly accounts</button>}
      {nativeWeekly?.canContinue && <button disabled={processingWeeklyFinances} onClick={() => void recoverNativeWeekly("continue")}>Continue saved weekly accounts</button>}
      {nativeWeekly?.canResume && <button disabled={processingWeeklyFinances} onClick={() => void recoverNativeWeekly("resume")}>Resume saved weekly accounts</button>}
    </section>
  );

  if (status === "SIGN_IN" || registrationState)
    return (
      <AuthScreen
        mode={authMode}
        setMode={setAuthMode}
        onSubmit={authenticate}
        status={
          registrationState
            ? `Registration: ${registrationState.replaceAll("_", " ")}. Check your email, then await administrator approval.`
            : "Access is restricted to approved managers."
        }
      />
    );

  if ((!football || !career) && view === "store" && catalogue)
    return (
      <main className={appClass}>
        <TopBar
          title="THE GAFFER"
          subtitle="Load game credit store"
          credits={credits}
          onLogout={() => void logout()}
        />
        <StatusLine status={status} />
        <CommerceStore
          catalogue={catalogue}
          career={null}
          checkout={checkout}
        />
        <button
          className="text-button save-room-return"
          onClick={() => {
            setView("dashboard");
            window.location.hash = "";
            setStatus("");
          }}
        >
          ← RETURN TO SAVE ROOM
        </button>
      </main>
    );

  if (!football || !career)
    return (
      <main className={appClass}>
        <TopBar
          title="THE GAFFER"
          subtitle="Career disk library"
          credits={credits}
          onLogout={() => void logout()}
        />
        <StatusLine status={status} />
        <section className="window">
          <WindowTitle number="01" title="Saved careers" />
          {decisionRecoveryPanel}
          {weeklyRecoveryPanel}
      {reviewRecoveryPanel}
          {loadCapability && <p role="status">{loadBusy ? "Checking saved load…" : !nativeLoad ? "Saved-load recovery unavailable. Refresh the save room to retry." : nativeLoad.phase === "empty" ? "Choose Load career to start an ordinary load." : nativeLoad.reason ?? "An existing saved load must be resolved before another load."}</p>}
          {loadCapability && <button className="secondary" disabled={loadBusy} onClick={() => void loadLibrary()}>Refresh save room</button>}
          {careers.length === 0 && !status && (
            <div className="empty-state">
              <strong>NO CAREERS FOUND</strong>
              <span>Create your first management career below.</span>
            </div>
          )}
          <div className="career-cards">
            {careers.map((item) => (
              <article key={item.id}>
                <h2>{item.name}</h2>
                <p>{clubName(item.club_name)}</p>
                <dl className="career-save-meta">
                  <div>
                    <dt>LAST SAVED</dt>
                    <dd>{lastSavedLabel(item.last_saved_at)}</dd>
                  </div>
                  <div>
                    <dt>CAREER POINT</dt>
                    <dd>
                      SEASON {item.season} / WEEK {item.game_week}
                    </dd>
                  </div>
                </dl>
                <span>
                  {item.recovery_status === "healthy"
                    ? "✓ AUTOSAVE VERIFIED"
                    : "⚠ RECOVERED SAVE"}
                </span>
                <span>{item.manual_saves.length}/5 MANUAL SLOTS</span>
                <div className="career-actions">
                  {deleteConfirmationId === item.id ? (
                    <>
                      <button
                        className="danger"
                        disabled={deletingCareerId === item.id}
                        onClick={() => void deleteCareer(item)}
                      >
                        {deletingCareerId === item.id
                          ? "DELETING…"
                          : "CONFIRM DELETE"}
                      </button>
                      <button
                        className="secondary"
                        disabled={deletingCareerId === item.id}
                        onClick={() => {
                          setDeleteConfirmationId(null);
                          setStatus("");
                        }}
                      >
                        CANCEL
                      </button>
                    </>
                  ) : (
                    <>
                      {loadCapability ? <>
                        {nativeLoad?.phase === "empty" ? <button disabled={loadBusy || !credits} onClick={() => void loadAction(item, "begin")}>Load career · {credits?.unlimited ? "unlimited" : "1 credit"}</button> : null}
                        {nativeLoad?.careerID === item.id && nativeLoad.canCheckReceipt ? <button disabled={loadBusy} onClick={() => void loadAction(item, "check")}>Check saved load</button> : null}
                        {nativeLoad?.careerID === item.id && nativeLoad.canContinue ? <button disabled={loadBusy} onClick={() => void loadAction(item, "continue")}>Continue to career</button> : null}
                        {nativeLoad?.careerID === item.id && nativeLoad.canResume ? <button disabled={loadBusy} onClick={() => void loadAction(item, "resume")}>Resume saved career</button> : null}
                      </> : <button disabled>LOAD UNAVAILABLE</button>}
                      <button
                        className="secondary"
                        onClick={() => void manualSave(item)}
                      >
                        SAVE COPY
                      </button>
                      <button
                        className="danger"
                        onClick={() => void deleteCareer(item)}
                      >
                        DELETE
                      </button>
                    </>
                  )}
                </div>
              </article>
            ))}
          </div>
        </section>
        <section className="window">
          <WindowTitle number="02" title="New career" />
          <form
            className="new-career"
            onSubmit={(event) => void createCareer(event)}
          >
            <label>
              CAREER NAME
              <input
                required
                maxLength={80}
                value={careerName}
                onChange={(event) => setCareerName(event.target.value)}
              />
            </label>
            <fieldset className="career-start-options">
              <legend>HOW DO YOU WANT TO START?</legend>
              <button
                type="button"
                aria-pressed={careerStartMode === "quick"}
                onClick={chooseQuickStart}
              >
                QUICK START
                <small>We choose a Premier League club</small>
              </button>
              <button
                type="button"
                aria-pressed={careerStartMode === "choose"}
                onClick={() => {
                  setCareerStartMode("choose");
                  setCareerCountry("Europe");
                  setCareerLeague("Euro Super League");
                  setCareerClub("");
                }}
              >
                CHOOSE CLUB
                <small>Pick a league, then your team</small>
              </button>
            </fieldset>
            {careerStartMode === "quick" && (
              <div className="quick-start-result" role="status">
                <small>YOUR APPOINTMENT</small>
                <strong>{careerClub}</strong>
                <span>
                  Premier League ·{" "}
                  {reputationLabel(selectedCareerClub?.reputation)}
                </span>
                <button type="button" onClick={chooseQuickStart}>
                  PICK AGAIN
                </button>
              </div>
            )}
            {careerStartMode === "choose" && (
              <div className="career-club-picker">
                <label>
                  COUNTRY
                  <select
                    value={careerCountry}
                    onChange={(event) => {
                      const country = event.target.value;
                      const firstLeague = careerSetup?.leagues.find(
                        (league) => league.country === country,
                      );
                      setCareerCountry(country);
                      setCareerLeague(firstLeague?.name ?? "");
                      setCareerClub("");
                    }}
                  >
                    {careerSetup?.countries.map((country) => (
                      <option
                        disabled={!country.playable}
                        key={country.code}
                        value={country.name}
                      >
                        {country.name}
                        {country.playable ? "" : " · coming later"}
                      </option>
                    ))}
                  </select>
                </label>
                <label>
                  LEAGUE
                  <select
                    value={careerLeague}
                    onChange={(event) => {
                      setCareerLeague(event.target.value);
                      setCareerClub("");
                    }}
                  >
                    {countryLeagues.map((league) => (
                      <option key={league.name}>{league.name}</option>
                    ))}
                  </select>
                </label>
                <label>
                  CLUB
                  <select
                    required
                    value={careerClub}
                    onChange={(event) => setCareerClub(event.target.value)}
                  >
                    <option value="">Select your club…</option>
                    {countryLeagues
                      .find(({ name }) => name === careerLeague)
                      ?.clubs.map((club) => (
                        <option key={club.name} value={club.name}>
                          {club.name} · {reputationLabel(club.reputation)}
                        </option>
                      ))}
                  </select>
                </label>
                {selectedCareerClub && (
                  <p className="career-club-reputation" role="status">
                    {selectedCareerClub.name} · {careerCountry} ·{" "}
                    {selectedCareerClub.league} ·{" "}
                    <strong>
                      {reputationLabel(selectedCareerClub.reputation)}{" "}
                      reputation
                    </strong>
                  </p>
                )}
              </div>
            )}
            <button disabled={!careerClub}>START CAREER</button>
          </form>
        </section>
        <footer className="key-legend">
          <span>APPROVED MANAGERS ONLY</span>
          <span>ENTER SELECT</span>
          <span>R RETRY</span>
        </footer>
      </main>
    );

  const clubDivisions = clubDivisionLookup(
    football.divisions,
    economy?.club_directory,
  );
  const managedDivision = football.club.division;
  const activeCareerId = career.id;
  const activeCareerSeason = career.season;

  const playerManagerDismissed =
    report?.manager_news?.some(
      (item) => item.type === "dismissal" && item.player_manager === true,
    ) ?? false;
  const seasonReviewDestination =
    report && matchCompletedSeason(report) ? "season-review" : "office";
  const pendingRenewalDecisions =
    economy?.squad_contracts.filter((player) => player.is_owned && player.age >= 18 && player.renewal.expired)
      .length ?? 0;
  const pendingTrialistReviews =
    living?.youth.trialists.filter((trialist) => trialist.review_pending === true)
      .length ?? 0;

  const managedClubPlayed =
    report !== null &&
    [report.home_club, report.away_club].includes(football.club.name);

  function continueFromPerformance() {
    if (!report) return;
    if (report.competition === managedDivision) {
      setMatchDayStage("league-table");
      return;
    }
    if (
      matchNeedsEuropeanRoundup(
        report,
        isEuropeanCompetition(report.competition),
      )
    ) {
      setMatchDayStage("european-results");
      return;
    }
    void processWeeklyFinances();
  }

  function continueFromFinance() {
    if (!weeklyFinanceReport) return;
    if (weeklyFinanceReport.computerTransfers.length > 0) {
      setMatchDayStage("transfers");
      return;
    }
    void continueAfterFinance(seasonReviewDestination);
  }

  const completedAssistantReport =
    (matchDayStage === "assistant" ||
      (matchDayStage === "newspaper" && compactPostMatch)) &&
    managedClubPlayed
      ? buildAssistantSquadReport({
          players: football.squad.players,
          recentResults: recentClubResults(
            football.fixtures,
            football.club.name,
          ),
          recentFixtureIndexes: football.fixtures
            .filter(
              (fixture) =>
                (fixture.home_club === football.club.name ||
                  fixture.away_club === football.club.name) &&
                fixture.home_goals !== null &&
                fixture.away_goals !== null,
            )
            .sort((left, right) => left.date.localeCompare(right.date))
            .slice(-4)
            .map((fixture) => fixture.fixture_index),
          tablePosition: currentTablePosition(
            football.divisions,
            football.club.name,
          ),
          latestMatch:
            report.statistics?.home && report.statistics.away
              ? {
                  key: `${report.fixture_index ?? "fixture"}-${report.fixture_date ?? "date"}-${report.home_club}-${report.away_club}`,
                  managedClub: football.club.name,
                  homeClub: report.home_club,
                  awayClub: report.away_club,
                  homeGoals: report.home_goals,
                  awayGoals: report.away_goals,
                  tactics: report.tactics,
                  statistics: report.statistics,
                }
              : null,
        })
      : null;

  function continueFromAssistantReport() {
    if (!completedAssistantReport) return;
    const saved: SavedAssistantReport = { ...completedAssistantReport };
    if (report) {
      saved.match = {
        home_club: report.home_club,
        away_club: report.away_club,
        home_goals: report.home_goals,
        away_goals: report.away_goals,
        statistics: report.statistics,
        lineups: report.lineups,
        ratings: report.ratings,
        man_of_the_match: report.man_of_the_match,
        aggregate_context: report.aggregate_context,
        resolution: report.resolution,
        penalties: report.penalties,
      };
    }
    setSavedAssistantReport(saved);
    try {
      sessionStorage.setItem(
        `gaffer-assistant-report-${activeCareerId}`,
        JSON.stringify(saved),
      );
    } catch {
      // The in-memory report remains available if session storage is full.
    }
    continueFromMatchReview();
  }

  function continueFromMatchReview() {
    if (playerManagerDismissed) {
      void processWeeklyFinances("dismissal-office");
    } else if (postMatchAccountsProcessed) {
      void continueAfterFinance(seasonReviewDestination);
    } else if (compactPostMatch) {
      void processWeeklyFinances("office");
    } else {
      continueFromPerformance();
    }
  }

  function finishMatchReview() {
    setReport(null);
    setPostMatchAccountsProcessed(false);
    if (!weeklyCapability) setWeeklyFinanceReport(null); // Retain the acknowledged ledger after leaving its presentation.
    setMatchInProgress(false);
    setMatchDayStage("none");
    setView("dashboard");
    sessionStorage.removeItem(`gaffer-live-match-${activeCareerId}`);
    sessionStorage.removeItem(
      `gaffer-playback-${activeCareerId}-${activeCareerSeason}-${report?.match_week ?? displayedGameWeek}`,
    );
    window.location.hash = `/career/${activeCareerId}/dashboard`;
  }

  function continueFromSeasonLaunch() {
    localStorage.setItem(
      `gaffer-season-launch-${activeCareerId}-${activeCareerSeason}`,
      "seen",
    );
    if (report?.season_completed) {
      setReport(null);
      setMatchDayStage("none");
      setView("dashboard");
      sessionStorage.removeItem(`gaffer-live-match-${activeCareerId}`);
      window.location.hash = `/career/${activeCareerId}/dashboard`;
      setStatus(
        "New season opened · advance through five pre-season weeks before friendly fixture 1.",
      );
    } else {
      setMatchDayStage("preview");
    }
  }

  const nextPostMatchDestinationLabel =
    pendingTrialistReviews > 0
      ? "TRIALIST REVIEW"
      : seasonReviewDestination === "season-review"
        ? "SEASON REVIEW"
        : "MANAGER OFFICE";
  const performanceDestinationLabel = report
    ? report.competition === football.club.division
      ? "LEAGUE TABLE"
      : matchNeedsEuropeanRoundup(
            report,
            isEuropeanCompetition(report.competition),
          )
        ? "EUROPEAN RESULTS"
        : "WEEKLY FINANCES"
    : "WEEKLY FINANCES";
  const seasonReviewMovements = report?.season_review?.movements ?? [];
  const matchReviewAction = {
    label: processingWeeklyFinances
      ? "BALANCING THE BOOKS…"
      : playerManagerDismissed || compactPostMatch || postMatchAccountsProcessed
        ? "CONTINUE · MANAGER OFFICE →"
        : `CONTINUE · ${performanceDestinationLabel} →`,
    onContinue: continueFromMatchReview,
    disabled: processingWeeklyFinances || processingLivingCommand,
  };
  const nextRequiredAction: {
    label: string;
    onContinue: () => void;
    disabled?: boolean;
  } | null =
    reviewCapability && activeRecoveryFamily === "review" && nativeReview && !reviewResult
      ? { label: nativeReview.canResume ? "RESUME SAVED OFFER REVIEW →" : nativeReview.canContinue ? "CONTINUE SAVED OFFER REVIEW →" : nativeReview.canCheckReceipt ? "CHECK SAVED OFFER REVIEW →" : "REFRESH OFFER REVIEW STATUS →", onContinue: () => void recoverNativeReview(nativeReview.canResume ? "resume" : nativeReview.canContinue ? "continue" : nativeReview.canCheckReceipt ? "check" : "status"), disabled: reviewBusy }
      : decisionCapability && decisionOwnsStage && !decisionResult
      ? {
          label: nativeDecision.canResume ? "RESUME SAVED DECISION →" : nativeDecision.canContinue ? "CONTINUE SAVED DECISION →" : nativeDecision.canCheckReceipt ? "CHECK SAVED DECISION →" : "REFRESH DECISION STATUS →",
          onContinue: () => void recoverNativeDecision(nativeDecision.canResume ? "resume" : nativeDecision.canContinue ? "continue" : nativeDecision.canCheckReceipt ? "check" : "status"), disabled: decisionBusy,
        }
      : activeRecoveryFamily === "weekly" && weeklyCapability && nativeWeekly && nativeWeekly.phase !== "empty" && !weeklyFinanceReport && !(nativeWeekly.phase === "due" && report)
      ? {
          label: nativeWeekly.canResume ? "RESUME SAVED WEEKLY ACCOUNTS →" : nativeWeekly.canContinue ? "CONTINUE SAVED WEEKLY ACCOUNTS →" : nativeWeekly.canCheckReceipt ? "CHECK SAVED WEEKLY ACCOUNTS →" : nativeWeekly.phase === "due" ? "PROCESS WEEKLY ACCOUNTS →" : "REFRESH WEEKLY ACCOUNTS STATUS →",
          onContinue: () => { if (nativeWeekly.phase === "due") void processWeeklyFinances(); else void recoverNativeWeekly(nativeWeekly.canResume ? "resume" : nativeWeekly.canContinue ? "continue" : nativeWeekly.canCheckReceipt ? "check" : "status"); },
          disabled: processingWeeklyFinances,
        }
      : activeRecoveryFamily === "match" && matchCapability && nativeMatch && nativeMatch.phase !== "empty" && !report && !savedMatchSummary
      ? {
          label: nativeMatch.canResume ? "RESUME SAVED MATCH →" : nativeMatch.canContinue ? "VIEW SAVED RESULT →" : nativeMatch.canCheckReceipt ? "CHECK SAVED MATCH →" : "REFRESH SAVED MATCH STATUS →",
          onContinue: () => void recoverNativeMatch(nativeMatch.canResume ? "resume" : nativeMatch.canContinue ? "continue" : nativeMatch.canCheckReceipt ? "check" : "status"),
          disabled: processingMatchSubmission,
        }
      : matchDayStage === "none" && matchCapability && continueStep === "transfer-offers"
      ? reviewCapability && nativeReview?.phase === "due" && economy && reviewInboxValid(economy)
        ? { label: "REVIEW TRANSFER INBOX →", onContinue: () => { setMarketSection("offers"); navigate("market"); }, disabled: reviewBusy }
        : { label: "TRANSFER INBOX REVIEW UNAVAILABLE", onContinue: () => setStatus("Transfer inbox review is unavailable in this build."), disabled: true }
      : matchDayStage === "none"
      ? {
          label: processingPreseasonWeek
            ? `SAVING · ${processingPreseasonWeek.toUpperCase()}…`
            : `CONTINUE · ${continueActionLabel.toUpperCase()} →`,
          onContinue: continueCareer,
          disabled:
            processingLivingCommand ||
            processingEconomyCommand ||
            (view === "team" &&
              continueStep === "next-match" &&
              !(
                nextFixture?.watchable_final &&
                ![nextFixture.home_club, nextFixture.away_club].includes(
                  football.club.name,
                )
              ) &&
              lineupIssues(football.squad.players, starting, bench, formation)
                .length > 0),
        }
      : matchDayStage === "newspaper" && report
        ? managedClubPlayed && !compactPostMatch
          ? {
              label: "CONTINUE · ASSISTANT'S SQUAD REPORT →",
              onContinue: () => setMatchDayStage("assistant"),
            }
          : {
              ...matchReviewAction,
              onContinue: managedClubPlayed
                ? continueFromAssistantReport
                : continueFromMatchReview,
            }
        : ["league-table", "european-results"].includes(matchDayStage) && report
          ? {
              label: processingWeeklyFinances
                ? "BALANCING THE BOOKS…"
                : "CONTINUE · WEEKLY FINANCES →",
              onContinue: () => void processWeeklyFinances(),
              disabled: processingWeeklyFinances,
            }
          : matchDayStage === "finance" && weeklyFinanceReport
            ? {
                label:
                  weeklyFinanceReport.computerTransfers.length > 0
                    ? "CONTINUE · TRANSFER ROUND-UP →"
                    : `CONTINUE · ${nextPostMatchDestinationLabel} →`,
                onContinue: continueFromFinance,
              }
            : matchDayStage === "transfers" && weeklyFinanceReport
              ? {
                  label: `CONTINUE · ${nextPostMatchDestinationLabel} →`,
                  onContinue: () =>
                    void continueAfterFinance(seasonReviewDestination),
                }
              : matchDayStage === "trialists" && living
                ? {
                    label:
                      pendingTrialistReviews + pendingRenewalDecisions > 0
                        ? "REVIEW CLUB DECISIONS TO CONTINUE"
                        : trialistReviewDestination === "season-review"
                          ? "CONTINUE · SEASON REVIEW →"
                          : "CONTINUE · MANAGER OFFICE →",
                    onContinue: () => {
                      if (trialistReviewDestination === "office")
                        finishMatchReview();
                      else setMatchDayStage(trialistReviewDestination);
                    },
                    disabled:
                      pendingTrialistReviews + pendingRenewalDecisions > 0 ||
                      processingLivingCommand ||
                      processingEconomyCommand,
                  }
                : matchDayStage === "assistant"
                  ? {
                      ...matchReviewAction,
                      onContinue: continueFromAssistantReport,
                    }
                  : matchDayStage === "season-review" && report?.season_review
                    ? {
                        label:
                          !seasonReviewMovementsVisible &&
                          seasonReviewMovements.length > 0
                            ? "CONTINUE · PROMOTIONS & RELEGATIONS →"
                            : `CONTINUE · SEASON ${report.season_review.next_season} →`,
                        onContinue: () => {
                          if (
                            !seasonReviewMovementsVisible &&
                            seasonReviewMovements.length > 0
                          ) {
                            setSeasonReviewMovementsVisible(true);
                            return;
                          }
                          setSeasonReviewMovementsVisible(false);
                          setMatchDayStage("season-launch");
                          setStatus(
                            `Season ${report.season_review!.next_season} begins with a refreshed transfer budget.`,
                          );
                        },
                      }
                    : null;
  function continueRequiredStep() {
    if (!nextRequiredAction || nextRequiredAction.disabled) return;
    if (archivedNeutralReport) {
      setArchivedNeutralReport(null);
      sessionStorage.removeItem(`gaffer-neutral-replay-${activeCareerId}`);
    }
    nextRequiredAction.onContinue();
  }

  postMatchContinueAction.current =
    (nextRequiredAction ? continueRequiredStep : null) ??
    (matchDayStage === "season-launch" && report?.season_completed
      ? continueFromSeasonLaunch
      : null);

  const nextRequiredActionLabel =
    postMatchAutoContinueStart === null || postMatchContinueCountdown === null
      ? nextRequiredAction?.label
      : `${nextRequiredAction?.label} · AUTO ${postMatchContinueCountdown}`;

  if (historicalSeason) {
    return (
      <main className={appClass}>
        <SeasonSquadHistory
          season={historicalSeason}
          close={() => setHistoricalSeason(null)}
        />
      </main>
    );
  }

  return (
    <main className={appClass}>
      <TopBar
        title={
          living?.manager.status === "unemployed"
            ? "UNEMPLOYED MANAGER"
            : clubName(football.club.name)
        }
        subtitle={
          living?.manager.status === "unemployed"
            ? `Seeking a new club · Season ${displayedSeason}, ${careerPeriod}`
            : `${football.club.division} · Season ${displayedSeason}, ${careerPeriod}`
        }
        credits={credits}
        onLogout={() => void logout()}
      />
      <StatusLine status={status} />
      {decisionRecoveryPanel}
      {weeklyRecoveryPanel}
      {reviewRecoveryPanel}
      {decisionResult && <section className="window" aria-label="Saved Club Decision outcome"><h2>Club Decision saved</h2><p>{decisionResult.contract_outcome?.message ?? `Academy outcome: ${decisionResult.academy_outcome}`}</p><p>{decisionResult.expired_contract_count} expired contracts · {decisionResult.pending_academy_review_count} academy reviews remaining.</p></section>}
      {activeRecoveryFamily === "match" && matchCapability && !report && !savedMatchSummary && nativeMatch?.phase !== "empty" && <section className="window" aria-label="Saved match recovery">
        <p>Only free saved-match recovery is available until the existing outcome is resolved.</p>
        <button disabled={processingMatchSubmission} onClick={() => void recoverNativeMatch("status")}>Refresh saved match status</button>
        {nativeMatch?.canCheckReceipt && <button disabled={processingMatchSubmission} onClick={() => void recoverNativeMatch("check")}>Check saved match</button>}
        {nativeMatch?.canContinue && <button disabled={processingMatchSubmission} onClick={() => void recoverNativeMatch("continue")}>View saved result</button>}
        {nativeMatch?.canResume && <button disabled={processingMatchSubmission} onClick={() => void recoverNativeMatch("resume")}>Resume saved match</button>}
      </section>}
      {savedMatchSummary && <section className="window" aria-label="Saved match summary">
        <WindowTitle number="01" title="Saved match summary" />
        <p>The original highlight replay is unavailable. This is the saved score and commentary.</p>
        <h2>{savedMatchSummary.home_club} {savedMatchSummary.home_goals}–{savedMatchSummary.away_goals} {savedMatchSummary.away_club}</h2>
        <p>{savedMatchSummary.competition} · {savedMatchSummary.fixture_date}</p>
        {savedMatchSummary.penalties && <p>Penalties {savedMatchSummary.penalties.home}–{savedMatchSummary.penalties.away}</p>}
        {weeklyCapability && <button disabled={processingWeeklyFinances} onClick={() => void processWeeklyFinances()}>Continue · weekly accounts</button>}
        <ol>{savedMatchSummary.timeline.map((action) => <li key={action.action_id}>{action.minute}′ {action.commentary}</li>)}</ol>
      </section>}

      {!matchInProgress &&
        archivedNeutralReport &&
        (matchDayStage === "none" ||
          (matchDayStage === "season-review" &&
            report === archivedNeutralReport)) && (
          <button
            className="text-button archived-replay-button"
            onClick={() => {
              setReport(archivedNeutralReport);
              setReplayReturnStage(matchDayStage);
              setMatchInProgress(true);
              setView("report");
              window.location.hash = `/career/${career.id}/report`;
            }}
          >
            WATCH LAST NEUTRAL REPLAY · {archivedNeutralReport.home_club}{" "}
            {archivedNeutralReport.home_goals}–
            {archivedNeutralReport.away_goals} {archivedNeutralReport.away_club}
          </button>
        )}
      {!matchInProgress && nextRequiredAction && (
        <div
          aria-label="Next required step"
          className="continue-bar"
          id="next-required-step-top"
          role="region"
        >
          <span>NEXT REQUIRED STEP</span>
          <button
            disabled={nextRequiredAction.disabled}
            id="next-required-step-button-top"
            onClick={continueRequiredStep}
          >
            {nextRequiredActionLabel}
          </button>
        </div>
      )}
      <div className="game-layout">
        {matchInProgress ? (
          <nav className="side-menu match-menu" aria-label="Match controls">
            <button aria-current="page">
              {matchDayStage === "lineups"
                ? "TEAMSHEET"
                : replayReturnStage
                  ? "REPLAY"
                  : "LIVE MATCH"}
            </button>
            {matchDayStage !== "lineups" && !replayReturnStage && (
              <button
                onClick={() =>
                  window.dispatchEvent(
                    new CustomEvent("gaffer-match-panel", {
                      detail: "tactics",
                    }),
                  )
                }
              >
                TACTICS
              </button>
            )}
            {matchDayStage !== "lineups" && !replayReturnStage && (
              <button
                onClick={() =>
                  window.dispatchEvent(
                    new CustomEvent("gaffer-match-panel", { detail: "subs" }),
                  )
                }
              >
                TEAM / SUBS
              </button>
            )}
            <p>CLUB MENUS RETURN IN THE MANAGER OFFICE</p>
          </nav>
        ) : (
          <nav
            className={`side-menu${postMatchNavigationLocked ? " guided-flow-menu" : ""}`}
            aria-label={
              postMatchNavigationLocked
                ? "Career sections locked during post-match review"
                : "Career sections"
            }
          >
            {views
              .filter(
                (item) =>
                  living?.manager.status !== "unemployed" ||
                  [
                    "dashboard",
                    "career",
                    "competitions",
                    "fixtures",
                    "cups",
                    "statistics",
                    "clubs",
                    "store",
                    "manual",
                  ].includes(item.key),
              )
              .map((item) => (
                <button
                  key={item.key}
                  aria-current={view === item.key ? "page" : undefined}
                  aria-disabled={
                    postMatchNavigationLocked ||
                    (item.key === "statistics" && !statisticsUnlocked)
                  }
                  disabled={postMatchNavigationLocked}
                  onClick={() => navigate(item.key)}
                >
                  {item.hotkey && <kbd>{item.hotkey}</kbd>}
                  {item.label}
                </button>
              ))}
            {!statisticsUnlocked && (
              <p className="statistics-lock-note" role="status">
                STATISTICS UNLOCK AFTER 4 LEAGUE MATCHES ·{" "}
                {Math.min(completedLeagueGames, 4)}/4 PLAYED
              </p>
            )}
            <button
              disabled={postMatchNavigationLocked}
              onClick={() => void returnToSaveRoom()}
            >
              ESC Save room
            </button>
            {postMatchNavigationLocked && (
              <p className="guided-flow-instruction">
                FOLLOW THE YELLOW BUTTONS TO RETURN TO THE MANAGER OFFICE
              </p>
            )}
          </nav>
        )}
        <section
          className="game-screen"
          ref={gameScreenRef}
          tabIndex={-1}
          aria-label="Game content"
        >
          {uncertainWrite && (
            <section role="alert" className="weekly-finance-report">
              <h2>Check the saved career before continuing</h2>
              <p>{uncertainWrite}</p>
              <button
                disabled={recoveringCareer}
                onClick={() => void restoreSavedOffice()}
              >
                {recoveringCareer
                  ? "REFRESHING SAVED CAREER…"
                  : "REFRESH SAVED CAREER"}
              </button>
            </section>
          )}
          {matchDayStage === "appointment" && appointmentAnnouncement && (
            <AppointmentNewspaper
              assistantBriefing={
                <RecoveryAssistantBriefing
                  players={football.squad.players}
                  objective={
                    appointmentAnnouncement.objective ??
                    living?.board.objective ??
                    "Consolidate"
                  }
                  apply={applyRecoveryPlan}
                  processing={processingLivingCommand}
                />
              }
              announcement={appointmentAnnouncement}
              continueToOffice={enterManagerOfficeAfterAppointment}
              processing={processingLivingCommand}
            />
          )}
          {matchDayStage === "season-launch" &&
            nextFixture &&
            economy &&
            living && (
              <SeasonLaunchNewspaper
                career={career}
                club={football.club}
                economy={economy}
                objective={living.board.objective}
                boardConfidence={living.board.confidence}
                previousSeason={living.manager.history.find(
                  (entry) => entry.season === career.season - 1,
                )}
                continueToPreview={continueFromSeasonLaunch}
                continueLabel={
                  report?.season_completed
                    ? `CONTINUE → MANAGER OFFICE${postMatchContinueCountdown === null ? "" : ` · AUTO ${postMatchContinueCountdown}`}`
                    : undefined
                }
              />
            )}
          {matchDayStage === "preview" && nextFixture && (
            <PreMatchBuildUp
              fixture={nextFixture}
              clubNameValue={football.club.name}
              players={football.squad.players}
              starting={starting}
              recentResults={recentClubResults(
                football.fixtures,
                football.club.name,
              )}
              boardConfidence={living?.board.confidence ?? 50}
              editionKey={`${career.season}-${displayedGameWeek}`}
              instantResult={playbackMode === "instant"}
              kickOff={() => void playNextMatch(true)}
              simulate={
                nextFixture.watchable_final === true &&
                ![nextFixture.home_club, nextFixture.away_club].includes(
                  football.club.name,
                )
                  ? () => void playNextMatch(true, true)
                  : undefined
              }
              back={() => setMatchDayStage("none")}
              processing={processingMatchSubmission}
            />
          )}
          {matchDayStage === "lineups" && report && (
            <LineupPreview
              report={report}
              clubDivisions={clubDivisions}
              startMatch={() => {
                setMatchDayStage("none");
                setView("report");
                window.location.hash = `/career/${career.id}/report`;
              }}
            />
          )}
          {matchDayStage === "newspaper" &&
            report &&
            (compactPostMatch ? (
              <section
                className="instant-result-summary"
                aria-label={
                  report.playback_mode === "instant"
                    ? "Instant result summary"
                    : "Full time summary"
                }
              >
                <small>
                  {report.playback_mode === "instant"
                    ? "INSTANT RESULT"
                    : "FULL TIME"}{" "}
                  · {report.competition}
                </small>
                <h1>
                  {report.home_club} {report.home_goals}–{report.away_goals}{" "}
                  {report.away_club}
                </h1>
                {report.penalties && (
                  <p>
                    Penalties: {report.penalties.home}–{report.penalties.away}
                  </p>
                )}
                <p>
                  Player of the match: {report.man_of_the_match.player_name}
                </p>
                {report.board_review && <p>{report.board_review.detail}</p>}
                {report.manager_news
                  ?.filter((item) => item.player_manager)
                  .map((item) => (
                    <p role="alert" key={item.headline}>
                      {item.detail}
                    </p>
                  ))}
                <p>
                  The result is saved. Continue to handle accounts and any club
                  decisions.
                </p>
                <details open>
                  <summary>Read the newspaper</summary>
                  <NewspaperResult
                    report={report}
                    clubNameValue={football.club.name}
                    clubDivisions={clubDivisions}
                    recentResults={recentClubResults(
                      football.fixtures,
                      football.club.name,
                    )}
                    boardConfidence={living?.board.confidence ?? 50}
                    competitionExpectation={
                      living?.board.expectations?.find(
                        (expectation) => expectation.category === "cups",
                      )?.label ??
                      living?.narrative?.expectations.find(
                        (expectation) => expectation.category === "cups",
                      )?.label ??
                      null
                    }
                    editionKey={`${career.season}-${report.match_week ?? displayedGameWeek}`}
                    tablePosition={currentTablePosition(
                      football.divisions,
                      football.club.name,
                    )}
                  />
                </details>
                <details>
                  <summary>Match statistics and player ratings</summary>
                  <MatchDebrief report={report} />
                </details>
                {completedAssistantReport && (
                  <details>
                    <summary>Assistant's squad report</summary>
                    <AssistantSquadReport
                      savedReport={completedAssistantReport}
                      showMatchSummary={false}
                    />
                  </details>
                )}
                {report.competition === managedDivision && (
                  <details>
                    <summary>League table</summary>
                    <PostMatchLeagueTable
                      division={football.divisions.find(
                        (division) => division.name === managedDivision,
                      )}
                      managedClub={football.club.name}
                      chairmanObjective={
                        living?.board.objective ??
                        "Awaiting chairman's briefing"
                      }
                    />
                  </details>
                )}
                {matchNeedsEuropeanRoundup(
                  report,
                  isEuropeanCompetition(report.competition),
                ) && (
                  <details>
                    <summary>European results</summary>
                    <PostMatchEuropeanResults
                      competition={football.calendar.competition_details?.find(
                        (competition) =>
                          competition.name === report.competition,
                      )}
                      report={report}
                      managedClub={football.club.name}
                      clubDivisions={clubDivisions}
                    />
                  </details>
                )}
              </section>
            ) : (
              <NewspaperResult
                report={report}
                clubNameValue={football.club.name}
                clubDivisions={clubDivisions}
                recentResults={recentClubResults(
                  football.fixtures,
                  football.club.name,
                )}
                boardConfidence={living?.board.confidence ?? 50}
                competitionExpectation={
                  living?.board.expectations?.find(
                    (expectation) => expectation.category === "cups",
                  )?.label ??
                  living?.narrative?.expectations.find(
                    (expectation) => expectation.category === "cups",
                  )?.label ??
                  null
                }
                editionKey={`${career.season}-${report.match_week ?? displayedGameWeek}`}
                tablePosition={currentTablePosition(
                  football.divisions,
                  football.club.name,
                )}
              />
            ))}
          {matchDayStage === "league-table" && report && (
            <PostMatchLeagueTable
              division={football.divisions.find(
                (division) => division.name === football.club.division,
              )}
              managedClub={football.club.name}
              chairmanObjective={
                living?.board.objective ?? "Awaiting chairman's briefing"
              }
            />
          )}
          {matchDayStage === "european-results" && report && (
            <PostMatchEuropeanResults
              competition={football.calendar.competition_details?.find(
                (competition) => competition.name === report.competition,
              )}
              report={report}
              managedClub={football.club.name}
              clubDivisions={clubDivisions}
            />
          )}
          {((matchDayStage === "season-review" && !report?.season_review) ||
            (matchDayStage === "season-launch" &&
              (!nextFixture || !economy || !living))) && (
            <section role="alert" className="weekly-finance-report">
              <h2>Season summary unavailable</h2>
              <p>
                Refresh the saved career to return to the manager office. This
                does not replay the match or charge a load credit.
              </p>
              <button
                disabled={recoveringCareer}
                onClick={() => void restoreSavedOffice()}
              >
                {recoveringCareer
                  ? "RESTORING SAVED CAREER…"
                  : "RETURN TO SAVED MANAGER OFFICE"}
              </button>
            </section>
          )}
          {matchDayStage === "season-review" && report?.season_review && (
            <SeasonReview
              review={report.season_review}
              showMovements={seasonReviewMovementsVisible}
            />
          )}
          {matchDayStage === "finance" && weeklyFinanceReport && (
            <WeeklyFinanceResult report={weeklyFinanceReport} />
          )}
          {matchDayStage === "transfers" && weeklyFinanceReport && (
            <ComputerTransferRoundup
              transfers={weeklyFinanceReport.computerTransfers}
            />
          )}
          {matchDayStage === "trialists" && living && economy && (
            <RoutineDecisions
              economy={economy}
              living={living}
              formation={formation}
              economyCommand={economyCommand}
              livingCommand={livingCommand}
              processing={decisionBusy || processingLivingCommand || processingEconomyCommand}
            />
          )}
          {matchDayStage === "assistant" && completedAssistantReport && (
            <AssistantSquadReport
              savedReport={completedAssistantReport}
              match={report}
            />
          )}
          {matchDayStage === "none" && (
            <>
              {view === "dashboard" && (
                <Dashboard
                  openJobInbox={() => {
                    setLivingSection("manager");
                    setCareerAttention("approach");
                    navigate("career");
                  }}
                  football={football}
                  formation={formation}
                  tactics={teamTactics}
                  starting={starting}
                  nextFixture={nextFixture}
                  living={living}
                  economy={economy}
                  viewClub={(club) => {
                    setClubBrowserTarget(club);
                    navigate("clubs");
                  }}
                  applyForJob={(club) =>
                    void livingCommand({
                      operation: "apply-job",
                      club_name: club,
                    })
                  }
                  onPlay={() => void playNextMatch()}
                />
              )}
              {view === "squad" && (
                <Squad
                  players={filteredPlayers}
                  contracts={economy?.squad_contracts ?? []}
                  mainSquadCount={
                    football.squad.main_squad_count ??
                    football.squad.players.filter(
                      (player) => (player.squad_status ?? "main") === "main",
                    ).length
                  }
                  reserveSquadCount={
                    football.squad.reserve_squad_count ??
                    football.squad.players.filter(
                      (player) => player.squad_status === "reserve",
                    ).length
                  }
                  mainSquadLimit={football.squad.main_squad_limit ?? 25}
                  overallSquadLimit={football.squad.overall_squad_limit ?? 35}
                  filter={playerFilter}
                  setFilter={setPlayerFilter}
                  selected={selected}
                  select={setSelectedPlayer}
                  starting={starting}
                  bench={bench}
                  command={economyCommand}
                  trialists={living?.youth.trialists ?? []}
                  trialistLimit={living?.youth.trialist_limit ?? 10}
                  youthPlayerLimit={living?.youth.under_18_limit ?? 10}
                  trialistCommand={livingCommand}
                  processingTrialist={processingLivingCommand}
                  withdrawalLocked={
                    economy !== null &&
                    economy.finance.cash_minor_units <
                      -economy.finance.overdraft_limit_minor_units
                  }
                />
              )}
              {view === "team" && (
                <TeamSelection
                  players={football.squad.players}
                  starting={starting}
                  bench={bench}
                  assign={assignStarter}
                  assignSubstitute={assignSubstitute}
                  toggleSubstitute={toggleSubstitute}
                  autoSelect={autoSelectTeam}
                  formation={formation}
                  setFormation={setFormation}
                  tactics={teamTactics}
                  setTactics={setTeamTactics}
                  individualTactics={individualTactics}
                  setIndividualTactics={setIndividualTactics}
                  opponent={
                    nextFixture
                      ? nextFixture.home_club === football.club.name
                        ? nextFixture.away_club
                        : nextFixture.home_club
                      : "Unknown Club"
                  }
                  playback={playbackMode}
                  setPlayback={(value) => {
                    setPlaybackMode(value);
                    localStorage.setItem("gaffer-playback-mode", value);
                  }}
                  saveDraft={saveDraft}
                  play={() => void playNextMatch()}
                  playDisabled={
                    summerTraining ||
                    processingLivingCommand ||
                    processingEconomyCommand
                  }
                />
              )}
              {view === "clubs" && economy && (
                <ClubBrowser
                  key={clubBrowserTarget ?? football.club.name}
                  divisions={football.divisions}
                  managedClub={football.club.name}
                  managedDivision={football.club.division}
                  economy={economy}
                  command={economyCommand}
                  targetClub={clubBrowserTarget}
                  living={living}
                  respondToApproach={(command) => livingCommand(command)}
                />
              )}
              {view === "competitions" && (
                <Competitions
                  key={football.club.name}
                  divisions={football.divisions}
                  cups={football.calendar.cups}
                  club={football.club.name}
                />
              )}
              {view === "fixtures" && (
                <Fixtures
                  fixtures={football.fixtures}
                  clubNameValue={football.club.name}
                  season={career.season}
                  clubDivisions={clubDivisions}
                />
              )}
              {view === "cups" && (
                <CupFixturesAndResults
                  competitions={football.calendar.competition_details ?? []}
                  managedClub={football.club.name}
                  clubDivisions={clubDivisions}
                />
              )}
              {view === "statistics" && (
                <Statistics
                  divisions={football.divisions}
                  fixtures={football.fixtures}
                  clubDivision={football.club.division}
                  managedClub={football.club.name}
                />
              )}
              {view === "manual" && <UserManual />}
              {view === "report" && matchInProgress && (
                <MatchReportBoundary
                  key={`${career.id}-${career.season}-${report?.match_week ?? displayedGameWeek}`}
                  onRecover={() => {
                    sessionStorage.removeItem(`gaffer-live-match-${career.id}`);
                    sessionStorage.removeItem(
                      `gaffer-playback-${career.id}-${career.season}-${report?.match_week ?? displayedGameWeek}`,
                    );
                    setMatchInProgress(false);
                    setReplayReturnStage(null);
                    if (replayReturnStage === "none") setReport(null);
                    setMatchDayStage(replayReturnStage ?? "newspaper");
                    setView("dashboard");
                    window.location.hash = `/career/${career.id}/dashboard`;
                    setStatus(
                      report
                        ? `Match display recovered · saved result ${report.home_club} ${report.home_goals}–${report.away_goals} ${report.away_club}. Continue from the result report.`
                        : "The match result is safe. Continue from the result report.",
                    );
                  }}
                >
                  <Report
                    report={
                      report && replayReturnStage
                        ? { ...report, playback_mode: "full" }
                        : report
                    }
                    playbackKey={`${career.id}-${career.season}-${report?.match_week ?? displayedGameWeek}`}
                    reducedMotion={reducedMotion}
                    managedClub={football.club.name}
                    substitutes={football.squad.players
                      .filter((player) => bench.includes(player.selection_key))
                      .map((player) => ({
                        selection_key: player.selection_key,
                        name: player.name,
                        position: player.position,
                        skill: player.skill,
                      }))}
                    squadPlayers={football.squad.players.map((player) => ({
                      selection_key: player.selection_key,
                      name: player.name,
                      position: player.position,
                      skill: player.skill,
                    }))}
                    formation={formation}
                    tactics={teamTactics}
                    replayOnly={replayReturnStage !== null}
                    onLiveManagementChange={updateLiveMatchManagement}
                    onFinished={() => {
                      setMatchInProgress(false);
                      if (replayReturnStage !== null) {
                        setReplayReturnStage(null);
                        setMatchDayStage(replayReturnStage);
                        if (replayReturnStage === "none") {
                          setReport(null);
                          setView("dashboard");
                          window.location.hash = `/career/${career.id}/dashboard`;
                        }
                        setStatus("Replay complete.");
                        return;
                      }
                      setMatchDayStage("newspaper");
                      setStatus("Full time · match result saved.");
                      void refreshMatchSquad(career.id);
                    }}
                  />
                </MatchReportBoundary>
              )}
              {view === "report" && !matchInProgress && (
                <AssistantSquadReport savedReport={savedAssistantReport} />
              )}
              {view === "decisions" && economy && living && (
                <RoutineDecisions
                  economy={economy}
                  living={living}
                  formation={formation}
                  economyCommand={economyCommand}
                  livingCommand={livingCommand}
                  processing={
                    decisionBusy || processingLivingCommand || processingEconomyCommand
                  }
                />
              )}
              {view === "market" && economy && (
                <Market
                  economy={economy}
                  command={economyCommand}
                  processing={
                    reviewBusy || decisionBusy || processingLivingCommand || processingEconomyCommand
                  }
                  pendingCommand={pendingEconomyCommand}
                  reviewOffers={reviewCapability && nativeReview?.phase === "due" && reviewInboxValid(economy) ? () => void recoverNativeReview("begin") : undefined}
                  reviewBusy={reviewBusy}
                  section={marketSection}
                  setSection={setMarketSection}
                  returnToOffice={() => navigate("dashboard")}
                  formation={formation}
                />
              )}
              {view === "finance" && economy && (
                <Finance economy={economy} command={economyCommand} />
              )}
              {view === "career" && living && (
                <LivingCareerScreen
                  players={football.squad.players}
                  applyRecoveryPlan={applyRecoveryPlan}
                  living={living}
                  command={livingCommand}
                  section={livingSection}
                  setSection={setLivingSection}
                  attention={careerAttention}
                  processing={processingLivingCommand}
                  openSeasonSquad={setHistoricalSeason}
                  clearAttention={() => setCareerAttention(null)}
                  viewClub={(club) => {
                    setClubBrowserTarget(club);
                    navigate("clubs");
                  }}
                />
              )}
            </>
          )}
          {view === "store" && catalogue && (
            <CommerceStore
              catalogue={catalogue}
              career={career}
              checkout={checkout}
            />
          )}
        </section>
      </div>
      {!matchInProgress && nextRequiredAction && (
        <div
          aria-label="Next required step at end of page"
          className="continue-bar continue-bar-mobile"
          id="next-required-step-bottom"
          role="region"
        >
          <span>NEXT REQUIRED STEP</span>
          <button
            disabled={nextRequiredAction.disabled}
            id="next-required-step-button-bottom"
            onClick={continueRequiredStep}
          >
            {nextRequiredActionLabel}
          </button>
        </div>
      )}
      {!matchInProgress && (
        <section className="accessibility-strip" aria-label="Display settings">
          <button
            aria-pressed={largeText}
            onClick={() => setLargeText(!largeText)}
          >
            Large text
          </button>
          <button
            aria-pressed={reducedMotion}
            onClick={() => setReducedMotion(!reducedMotion)}
          >
            Reduced motion
          </button>
        </section>
      )}
      {living?.job_search.offer && !uncertainWrite && !recoveringCareer && (
        <JobOfferDialog
          key={living.job_search.offer.offer_id}
          club={living.job_search.offer.club_name}
          processing={processingLivingCommand}
          respond={(accept) =>
            void livingCommand({
              operation: "respond-job-offer",
              offer_id: living.job_search.offer!.offer_id,
              accept,
            })
          }
        />
      )}
      {offerNotice && (
        <OfferResponseDialog
          key={offerNotice.id}
          title={offerNotice.title}
          message={offerNotice.message}
          close={() => setOfferNotice(null)}
        />
      )}
      <footer className="key-legend">
        <span>1–6 NAVIGATE</span>
        <span>↑↓ MOVE</span>
        <span>ENTER SELECT</span>
        <span>SPACE ASSIGN</span>
        <span>R RETRY</span>
      </footer>
    </main>
  );
}

function CommerceStore({
  catalogue,
  career,
  checkout,
}: {
  catalogue: CommerceCatalogue;
  career: Career | null;
  checkout: (product: CommerceProduct) => void;
}) {
  const money = (minor: number) =>
    new Intl.NumberFormat("en-GB", {
      style: "currency",
      currency: "GBP",
    }).format(minor / 100);

  return (
    <div className="commerce-store">
      <section className="window">
        <WindowTitle number="10" title="Store" />
        <p>
          Load game credits let you open a saved career. Chairman purchases are
          repeatable and can be used once in a selected career.
          {career && (
            <>
              {" "}
              Current career: <strong>{career.name}</strong> (
              {clubName(career.club_name)}).
            </>
          )}
        </p>
        <p className="store-notice" role="status">
          Apple purchases are not available in this build. Prices below are web reference prices.
        </p>
        <div className="product-grid">
          {catalogue.products.map((product) => (
            <article className="product-card" key={product.key}>
              <h3>{product.name}</h3>
              {product.cash_minor && (
                <p>{money(product.cash_minor)} cash injection</p>
              )}
              {product.quantity && <p>{product.quantity} career loads</p>}
              <strong>{money(product.price_minor)}</strong>
              <button disabled onClick={() => checkout(product)}>
                APPLE PURCHASES UNAVAILABLE
              </button>
            </article>
          ))}
        </div>
        <small>
          Apple prices and purchase terms will be shown before checkout is enabled.
        </small>
      </section>
    </div>
  );
}

function AuthScreen({
  mode,
  setMode,
  onSubmit,
  status,
}: {
  mode: "login" | "register";
  setMode: (mode: "login" | "register") => void;
  onSubmit: (event: FormEvent<HTMLFormElement>) => void;
  status: string;
}) {
  return (
    <main className="retro-app auth-screen">
      <TopBar
        title="THE GAFFER"
        subtitle="Restricted manager access"
        credits={null}
      />
      <section className="window auth-window">
        <WindowTitle
          number="00"
          title={mode === "login" ? "Manager login" : "Registration"}
        />
        <p role="status">{status}</p>
        <form onSubmit={onSubmit}>
          <label>
            EMAIL ADDRESS
            <input name="email" type="email" autoComplete="email" required />
          </label>
          <label>
            PASSWORD
            <input
              name="password"
              type="password"
              autoComplete={
                mode === "login" ? "current-password" : "new-password"
              }
              minLength={12}
              required
            />
          </label>
          {mode === "register" && (
            <label>
              CONFIRM PASSWORD
              <input
                name="password_confirmation"
                type="password"
                autoComplete="new-password"
                minLength={12}
                required
              />
            </label>
          )}
          <button>
            {mode === "login" ? "ENTER OFFICE" : "REQUEST ACCESS"}
          </button>
        </form>
        <button
          className="text-button"
          onClick={() => setMode(mode === "login" ? "register" : "login")}
        >
          {mode === "login"
            ? "Need access? Register"
            : "Already approved? Log in"}
        </button>
      </section>
    </main>
  );
}

function TopBar({
  title,
  subtitle,
  credits,
  onLogout,
}: {
  title: string;
  subtitle: string;
  credits: Credits | null;
  onLogout?: () => void;
}) {
  return (
    <header className="top-bar">
      <div>
        <p>THE GAFFER WEB EDITION - FOR FOOTBALL FANS EVERYWHERE</p>
        <h1>{title}</h1>
        <span>{subtitle}</span>
      </div>
      {(credits || onLogout) && (
        <div className="top-bar-actions">
          {credits && (
            <div className="credit-box">
              <strong>{credits.unlimited ? "∞" : credits.balance}</strong>
              <span>LOAD CREDITS</span>
            </div>
          )}
          {onLogout && (
            <button className="text-button logout-button" onClick={onLogout}>
              LOGOUT
            </button>
          )}
        </div>
      )}
    </header>
  );
}
function WindowTitle({ number, title }: { number: string; title: string }) {
  return (
    <header className="window-title">
      <span>{number}</span>
      <h2>{title}</h2>
      <i aria-hidden="true" />
    </header>
  );
}
function StatusLine({ status }: { status: string }) {
  return status ? (
    <p className="status-line" role="status">
      {status}
    </p>
  ) : null;
}

function contractOfferResponse(reason?: string) {
  switch (reason) {
    case "league_level":
      return "I'm looking to play at the highest level, so I won't join a club in this division.";
    case "league_wage":
      return "I'd need a better wage to play in this division.";
    case "club_reputation":
      return "I'm looking for a club with a stronger reputation. These terms aren't enough to change my mind.";
    case "contract_wage":
      return "I won't accept the weekly wage in this offer.";
    default:
      return "I won't accept these contract terms.";
  }
}

function wageOfferStep(demand: number) {
  return Math.max(1, Math.floor(demand / 100));
}

function wageOfferFloor(demand: number) {
  return Math.max(1, demand - 20 * wageOfferStep(demand));
}

function JobOfferDialog({
  club,
  processing,
  respond,
}: {
  club: string;
  processing: boolean;
  respond: (accept: boolean) => void;
}) {
  const dialog = useRef<HTMLDialogElement>(null);
  useEffect(() => {
    dialog.current?.showModal();
  }, []);
  return (
    <dialog
      ref={dialog}
      className="offer-response-dialog"
      aria-labelledby="job-offer-title"
      onCancel={(event) => event.preventDefault()}
    >
      <h2 id="job-offer-title">Job offer · {club}</h2>
      <p>{club} have offered you the manager's job. Do you want to accept?</p>
      <button disabled={processing} onClick={() => respond(true)}>
        Yes
      </button>
      <button autoFocus disabled={processing} onClick={() => respond(false)}>
        No
      </button>
    </dialog>
  );
}

function OfferResponseDialog({
  title,
  message,
  close,
}: {
  title: string;
  message: string;
  close: () => void;
}) {
  const dialog = useRef<HTMLDialogElement>(null);
  const [remaining, setRemaining] = useState(3);
  useEffect(() => {
    dialog.current?.showModal();
    const timer = window.setInterval(
      () => setRemaining((seconds) => seconds - 1),
      1000,
    );
    return () => window.clearInterval(timer);
  }, []);
  useEffect(() => {
    if (remaining <= 0) close();
  }, [remaining, close]);
  return (
    <dialog
      ref={dialog}
      className="offer-response-dialog"
      aria-labelledby="offer-response-title"
      onClose={close}
    >
      <h2 id="offer-response-title">{title}</h2>
      <p role="status">{message}</p>
      <button autoFocus onClick={close} aria-label="Close offer response">
        Close · {Math.max(1, remaining)}
      </button>
    </dialog>
  );
}

function Dashboard({
  openJobInbox,
  football,
  formation,
  tactics,
  starting,
  nextFixture,
  living,
  economy,
  viewClub,
  applyForJob,
  onPlay,
}: {
  openJobInbox: () => void;
  football: Football;
  formation: string;
  tactics: TeamTactics;
  starting: number[];
  nextFixture?: Fixture;
  living: LivingCareer | null;
  economy: Economy | null;
  viewClub: (club: string) => void;
  applyForJob: (club: string) => void;
  onPlay: () => void;
}) {
  const employed = living?.manager.status === "employed";
  const board = living?.board ?? null;
  const table =
    football.divisions.find(
      (division) => division.name === football.club.division,
    )?.table ?? football.divisions[0].table;
  const position =
    table.findIndex((row) => row.club_name === football.club.name) + 1;
  const recentForm = recentClubResults(football.fixtures, football.club.name);
  const formStrip: ("W" | "D" | "L" | "–")[] = [
    ...Array<"–">(Math.max(0, 5 - recentForm.length)).fill("–"),
    ...recentForm,
  ];
  const firstTeam = starting
    .map((key) =>
      football.squad.players.find((player) => player.selection_key === key),
    )
    .filter((player): player is Player => player !== undefined);
  const averageSkill = (players: Player[]) => {
    if (players.length === 0) return "–";
    const average = Math.round(
      players.reduce(
        (total, player) => total + filledSkillSegments(player.skill),
        0,
      ) / players.length,
    );
    return [
      "None",
      "Terrible",
      "Bad",
      "Not bad",
      "Good",
      "Very good",
      "Excellent",
      "Superb",
      "Supremo",
      "Ace",
    ][Math.max(0, Math.min(9, average - 1))];
  };
  const averageLabel = (
    players: Player[],
    score: (player: Player) => number,
    labels: string[],
  ) => {
    if (players.length === 0) return "–";
    const average = Math.round(
      players.reduce((total, player) => total + score(player), 0) /
        players.length,
    );
    return labels[Math.max(0, Math.min(labels.length - 1, average))];
  };
  const averageConfidence = averageLabel(
    firstTeam,
    (player) => confidenceLevel(player.confidence),
    [
      "–",
      "Depressed",
      "Low",
      "Steady",
      "Confident",
      "Flying",
      "Over-confident",
    ],
  );
  const averageFitness = averageLabel(
    firstTeam,
    (player) => fitnessLevel(player.condition),
    ["–", "Terrible", "Bad", "Not bad", "Good", "Very good", "Excellent"],
  );
  return (
    <>
      <WindowTitle number="01" title="Manager's office" />
      {!!living?.retirement_news?.length && (
        <aside
          className="club-approach-banner"
          aria-labelledby="retirement-news-title"
        >
          <div>
            <small>PRESEASON · CLUB NEWS</small>
            <strong id="retirement-news-title">
              Retiring at the end of the season
            </strong>
            <ul>
              {living.retirement_news.map((name, index) => (
                <li key={`${name}-${index}`}>{name}</li>
              ))}
            </ul>
          </div>
        </aside>
      )}
      {employed &&
        (living?.job_search.approaches.filter(
          (item) => item.status === "pending",
        ).length ?? 0) > 0 && (
          <aside
            className="club-approach-banner"
            aria-label="Job inbox notification"
          >
            <p>
              Job inbox ·{" "}
              {
                living!.job_search.approaches.filter(
                  (item) => item.status === "pending",
                ).length
              }{" "}
              approach awaiting your attention. These do not block your season.
            </p>
            <button onClick={openJobInbox}>OPEN JOB INBOX</button>
          </aside>
        )}
      <div className="dashboard-grid">
        {employed ? (
          <article className="feature-card">
            <small>NEXT FIXTURE</small>
            <h3>
              {nextFixture
                ? `${clubName(nextFixture.home_club)} v ${clubName(nextFixture.away_club)}`
                : "No fixture scheduled"}
            </h3>
            <p>
              {nextFixture
                ? `${nextFixture.date} · ${nextFixture.competition}`
                : "Season programme complete"}
            </p>
            <button disabled={!nextFixture} onClick={onPlay}>
              GO TO MATCH
            </button>
          </article>
        ) : (
          <AvailableJobs
            living={living}
            viewClub={viewClub}
            applyForJob={applyForJob}
          />
        )}
        {employed && (
          <>
            <article>
              <small>LEAGUE POSITION</small>
              <strong className="big-stat">{position || "–"}</strong>
              <p>{football.club.division}</p>
            </article>
            <article className="board-summary-card">
              <small>BOARD SUPPORT</small>
              <strong className="board-support-label">
                {board
                  ? boardSupportLabel(board.confidence)
                  : "Awaiting briefing"}
              </strong>
              <p>
                <b>CHAIRMAN&apos;S OBJECTIVE</b>
                <br />
                {board?.objective ??
                  "The board has not issued its objective yet."}
              </p>
              {board?.warning && (
                <p className="board-warning">{board.warning}</p>
              )}
            </article>
            <article className="office-finance-card">
              <small>FINANCE</small>
              {economy ? (
                <dl className="office-finance-snapshot">
                  <div>
                    <dt>TRANSFER FUND</dt>
                    <dd>
                      {budgetMoney(
                        economy.finance.available_transfer_funds_minor_units,
                      )}
                    </dd>
                  </div>
                  <div>
                    <dt>CLUB BALANCE</dt>
                    <dd>{money(economy.finance.cash_minor_units)}</dd>
                  </div>
                  <div>
                    <dt>OVERDRAFT LIMIT</dt>
                    <dd>
                      {money(economy.finance.overdraft_limit_minor_units)}
                    </dd>
                  </div>
                </dl>
              ) : (
                <strong>AWAITING ACCOUNTS</strong>
              )}
            </article>
          </>
        )}
        {employed && (
          <article>
            <small>FORM</small>
            <p
              className="form-strip"
              aria-label={
                recentForm.length > 0
                  ? `Recent form: ${recentForm.join(", ")}`
                  : "Recent form not yet available"
              }
            >
              {formStrip.map((result, index) => (
                <b
                  className={
                    result === "W"
                      ? "form-win"
                      : result === "D"
                        ? "form-draw"
                        : result === "L"
                          ? "form-loss"
                          : undefined
                  }
                  key={`${index}-${result}`}
                  title={
                    result === "W"
                      ? "Win"
                      : result === "D"
                        ? "Draw"
                        : result === "L"
                          ? "Loss"
                          : "No result"
                  }
                >
                  {result}
                </b>
              ))}
            </p>
          </article>
        )}
        {employed && (
          <article className="retro-team-summary">
            <header>
              <div>
                <small>FIRST TEAM AVERAGES</small>
                <strong>{football.club.name}</strong>
              </div>
              <span>
                FORMATION {formation.replaceAll("-standard", "").toUpperCase()}
              </span>
            </header>
            <div className="team-summary-content">
              <section>
                <h4>READINESS</h4>
                <dl>
                  <div>
                    <dt>Confidence</dt>
                    <dd>{averageConfidence}</dd>
                  </div>
                  <div>
                    <dt>Fitness</dt>
                    <dd>{averageFitness}</dd>
                  </div>
                  <div>
                    <dt>Energy</dt>
                    <dd>
                      {firstTeam.every(
                        (player) => player.availability === "Available",
                      )
                        ? "Electrified"
                        : "Mixed"}
                    </dd>
                  </div>
                  <div>
                    <dt>Morale</dt>
                    <dd>{averageConfidence}</dd>
                  </div>
                </dl>
              </section>
              <section>
                <h4>RATINGS</h4>
                <dl>
                  <div>
                    <dt>Goalkeeper</dt>
                    <dd>
                      <SkillWord
                        value={averageSkill(
                          playersForUnit(firstTeam, "goalkeeper"),
                        )}
                      />
                    </dd>
                  </div>
                  <div>
                    <dt>Defence</dt>
                    <dd>
                      <SkillWord
                        value={averageSkill(
                          playersForUnit(firstTeam, "defence"),
                        )}
                      />
                    </dd>
                  </div>
                  <div>
                    <dt>Midfield</dt>
                    <dd>
                      <SkillWord
                        value={averageSkill(
                          playersForUnit(firstTeam, "midfield"),
                        )}
                      />
                    </dd>
                  </div>
                  <div>
                    <dt>Attack</dt>
                    <dd>
                      <SkillWord
                        value={averageSkill(
                          playersForUnit(firstTeam, "attack"),
                        )}
                      />
                    </dd>
                  </div>
                </dl>
              </section>
              <section className="summary-tactics">
                <h4>TACTICS</h4>
                <dl>
                  {tacticOptions.map((tactic) => (
                    <div key={tactic.key}>
                      <dt>{tactic.label}</dt>
                      <dd>{tacticLabel(tactic.key, tactics[tactic.key])}</dd>
                    </div>
                  ))}
                </dl>
              </section>
            </div>
            <footer>
              TEAM VALUE{" "}
              <strong>
                {money(
                  football.squad.players.reduce(
                    (total, player) => total + player.valuation_minor_units,
                    0,
                  ),
                )}
              </strong>
            </footer>
          </article>
        )}
      </div>
    </>
  );
}

function AvailableJobs({
  living,
  viewClub,
  applyForJob,
}: {
  living: LivingCareer | null;
  viewClub: (club: string) => void;
  applyForJob: (club: string) => void;
}) {
  const vacancies = living?.vacancies ?? [];
  const activeOffer = living?.job_search.offer ?? null;

  return (
    <section className="available-jobs feature-card living-wide">
      <header>
        <small>AVAILABLE MANAGER JOBS</small>
        <h3>{vacancies.length} OPEN POSITIONS</h3>
      </header>
      {vacancies.length === 0 ? (
        <p>No suitable vacancies are currently available.</p>
      ) : (
        <div className="available-job-grid">
          {vacancies.map((club) => (
            <article key={club}>
              <small>
                {living?.job_search.recovery_club_name === club
                  ? "RECOVERY OPPORTUNITY"
                  : "VACANCY"}
              </small>
              <h3>{club}</h3>
              <div>
                <button className="secondary" onClick={() => viewClub(club)}>
                  VIEW CLUB
                </button>
                <button
                  disabled={activeOffer !== null}
                  onClick={() => applyForJob(club)}
                >
                  {activeOffer?.club_name === club
                    ? "JOB OFFER AWAITING DECISION"
                    : activeOffer
                      ? "DECIDE CURRENT OFFER"
                      : "APPLY FOR ROLE"}
                </button>
              </div>
            </article>
          ))}
        </div>
      )}
    </section>
  );
}

function Squad({
  players,
  contracts,
  mainSquadCount,
  reserveSquadCount,
  mainSquadLimit,
  overallSquadLimit,
  filter,
  setFilter,
  selected,
  select,
  starting,
  bench,
  command,
  trialists,
  trialistLimit,
  youthPlayerLimit,
  trialistCommand,
  processingTrialist,
  withdrawalLocked,
}: {
  players: Player[];
  contracts: EconomyPlayer[];
  mainSquadCount: number;
  reserveSquadCount: number;
  mainSquadLimit: number;
  overallSquadLimit: number;
  filter: string;
  setFilter: (value: string) => void;
  selected: Player | null;
  select: (key: number) => void;
  starting: number[];
  bench: number[];
  command: (
    command: Record<string, unknown>,
    onError?: (message: string) => void,
  ) => Promise<Economy | null>;
  trialists: YouthTrialist[];
  trialistLimit: number;
  youthPlayerLimit: number;
  trialistCommand: (command: Record<string, unknown>) => Promise<void>;
  processingTrialist: boolean;
  withdrawalLocked: boolean;
}) {
  const [openPlayerKey, setOpenPlayerKey] = useState<number | null>(null);
  const [squadSection, setSquadSection] = useState<"main" | "reserve">("main");
  const [movingPlayer, setMovingPlayer] = useState(false);
  const [moveError, setMoveError] = useState<string | null>(null);
  const [addingTrialist, setAddingTrialist] = useState(false);
  const openPlayer = players.find(
    (player) => player.selection_key === openPlayerKey,
  );
  const openPlayerContract = contracts.find(
    (player) => player.selection_key === openPlayerKey,
  );
  const movingReservePlayerToFullMainSquad =
    openPlayer?.squad_status === "reserve" && mainSquadCount >= mainSquadLimit;
  const visiblePlayers = players.filter(
    (player) => (player.squad_status ?? "main") === squadSection,
  );
  useEffect(() => {
    if (openPlayerKey === null) return;
    const closeOnEscape = (event: globalThis.KeyboardEvent) => {
      if (event.key === "Escape") setOpenPlayerKey(null);
    };
    window.addEventListener("keydown", closeOnEscape);
    return () => window.removeEventListener("keydown", closeOnEscape);
  }, [openPlayerKey]);
  const handleKey = (
    event: KeyboardEvent<HTMLButtonElement>,
    index: number,
  ) => {
    if (event.key === "ArrowDown")
      (
        event.currentTarget.parentElement?.children[index + 1] as
          HTMLElement | undefined
      )?.focus();
    if (event.key === "ArrowUp")
      (
        event.currentTarget.parentElement?.children[index - 1] as
          HTMLElement | undefined
      )?.focus();
  };
  return (
    <>
      <WindowTitle number="02" title="Squad & player dossier" />
      <div className="squad-sections" aria-label="Squad section">
        <button
          aria-pressed={squadSection === "main"}
          onClick={() => {
            setMoveError(null);
            setSquadSection("main");
          }}
        >
          MAIN SQUAD · {mainSquadCount}/{mainSquadLimit}
        </button>
        <button
          aria-pressed={squadSection === "reserve"}
          onClick={() => {
            setMoveError(null);
            setSquadSection("reserve");
          }}
        >
          RESERVES · {reserveSquadCount}
        </button>
        <span>
          TOTAL · {mainSquadCount + reserveSquadCount}/{overallSquadLimit}
        </span>
      </div>
      <div className="filter-bar" aria-label="Squad filters">
        {squadFilters.map((item) => (
          <button
            key={item}
            aria-pressed={filter === item}
            onClick={() => setFilter(item)}
          >
            {item}
          </button>
        ))}
      </div>
      <p className="squad-selection-key">
        <b>P</b> Picked <b>S</b> Substitute
      </p>
      {squadSection === "reserve" && (
        <section className="reserve-trialist-controls">
          <div>
            <small>RESERVE SQUAD TRIALS</small>
            <strong>
              {trialists.length}/{trialistLimit} TRIALISTS
            </strong>
            <strong>
              {players.filter((player) => player.age < 18).length}/
              {youthPlayerLimit} YOUTH PLAYERS
            </strong>
            <p>
              Invite a player aged 14–17 for one to four matches. Trialists
              cannot play for the first team and can only be signed on youth
              terms. They do not count towards either squad limit until they
              sign a contract.
            </p>
          </div>
          <button
            disabled={trialists.length >= trialistLimit}
            onClick={() => setAddingTrialist(true)}
          >
            {trialists.length >= trialistLimit
              ? "TRIALIST LIMIT REACHED"
              : "ADD TRIALIST"}
          </button>
        </section>
      )}
      <div className="squad-layout squad-layout-modal">
        <div className="squad-list" role="listbox" aria-label="Players">
          {visiblePlayers.length === 0 && (
            <p className="empty-state">
              {squadSection === "reserve"
                ? "NO PLAYERS IN THE RESERVE SQUAD"
                : "NO MAIN-SQUAD PLAYERS MATCH THIS FILTER"}
            </p>
          )}
          {visiblePlayers.map((player, index) => (
            <button
              role="option"
              aria-selected={selected?.selection_key === player.selection_key}
              key={player.selection_key}
              onClick={() => {
                select(player.selection_key);
                setMoveError(null);
                setOpenPlayerKey(player.selection_key);
              }}
              onKeyDown={(event) => handleKey(event, index)}
            >
              <span
                className="squad-selection-marker"
                aria-label={
                  starting.includes(player.selection_key)
                    ? "Picked"
                    : bench.includes(player.selection_key)
                      ? "Substitute"
                      : "Not selected"
                }
              >
                {starting.includes(player.selection_key)
                  ? "P"
                  : bench.includes(player.selection_key)
                    ? "S"
                    : "–"}
              </span>
              <span>{player.name}</span>
              <span>{player.position}</span>
              <span
                className="squad-age-position"
                aria-label={player.position + ", age " + player.age}
              >
                <span className="squad-age-label">Age </span>
                <span className="squad-mobile-position">
                  {positionShorthand(player.position)} ·{" "}
                </span>
                {player.age}
              </span>
              <span>
                {displayedPlayerValuation(
                  player.age,
                  money(player.valuation_minor_units),
                )}
              </span>
              {player.age < 18 ? (
                <span className="youth-rating-hidden">SKILLS ONLY</span>
              ) : (
                <SkillWord value={player.skill} />
              )}
              <span
                className={
                  player.availability === "Available" ? "available" : "warning"
                }
              >
                {player.availability}
                {player.suspension_matches > 0
                  ? ` · ${player.suspension_matches} match${player.suspension_matches === 1 ? "" : "es"}`
                  : ""}
              </span>
            </button>
          ))}
        </div>
      </div>
      {squadSection === "reserve" && trialists.length > 0 && (
        <section className="reserve-trialist-list" aria-label="Trialists">
          <h3>PLAYERS ON TRIAL</h3>
          <TrialistRoster
            command={trialistCommand}
            processing={processingTrialist}
            showReviewActions
            trialists={trialists}
            youthAtCapacity={
              players.filter((player) => player.age < 18).length >=
              youthPlayerLimit
            }
          />
        </section>
      )}
      {openPlayer && (
        <div
          className="player-modal-backdrop"
          role="presentation"
          onMouseDown={(event) => {
            if (event.target === event.currentTarget) setOpenPlayerKey(null);
          }}
        >
          <PlayerDossier
            close={() => setOpenPlayerKey(null)}
            command={command}
            contractPlayer={openPlayerContract}
            player={openPlayer}
            withdrawalLocked={withdrawalLocked}
            actions={
              <>
                <button
                  className="secondary"
                  disabled={movingPlayer || movingReservePlayerToFullMainSquad}
                  onClick={async () => {
                    setMoveError(null);
                    setMovingPlayer(true);
                    const moved = await command(
                      {
                        operation:
                          (openPlayer.squad_status ?? "main") === "reserve"
                            ? "move-to-main-squad"
                            : "move-to-reserves",
                        player_key: openPlayer.selection_key,
                      },
                      setMoveError,
                    );
                    setMovingPlayer(false);
                    if (moved) {
                      setOpenPlayerKey(null);
                      setSquadSection(
                        (openPlayer.squad_status ?? "main") === "reserve"
                          ? "main"
                          : "reserve",
                      );
                    }
                  }}
                >
                  {movingPlayer
                    ? "MOVING…"
                    : movingReservePlayerToFullMainSquad
                      ? "MAIN SQUAD FULL"
                      : (openPlayer.squad_status ?? "main") === "reserve"
                        ? "MOVE TO MAIN SQUAD"
                        : "MOVE TO RESERVES"}
                </button>
                {movingReservePlayerToFullMainSquad && (
                  <>
                    <p className="squad-move-message" role="alert">
                      The main squad already has {mainSquadLimit} players. Move
                      one player to the reserves before promoting this player.
                    </p>
                    <button
                      onClick={() => {
                        setMoveError(null);
                        setOpenPlayerKey(null);
                        setFilter("All");
                        setSquadSection("main");
                      }}
                    >
                      VIEW MAIN SQUAD
                    </button>
                  </>
                )}
                {moveError && (
                  <p className="squad-move-message" role="alert">
                    {moveError}
                  </p>
                )}
              </>
            }
          />
        </div>
      )}
      {addingTrialist && (
        <AddTrialistDialog
          close={() => setAddingTrialist(false)}
          command={trialistCommand}
          processing={processingTrialist}
        />
      )}
    </>
  );
}

function AddTrialistDialog({
  close,
  command,
  processing,
}: {
  close: () => void;
  command: (command: Record<string, unknown>) => Promise<void>;
  processing: boolean;
}) {
  const [position, setPosition] = useState("Goalkeeper");
  const [matches, setMatches] = useState(2);
  return (
    <div
      className="player-modal-backdrop"
      role="presentation"
      onMouseDown={(event) => {
        if (event.target === event.currentTarget) close();
      }}
    >
      <section
        aria-labelledby="add-trialist-title"
        aria-modal="true"
        className="transfer-player-detail player-modal"
        role="dialog"
      >
        <button className="detail-close" onClick={close}>
          CLOSE ×
        </button>
        <small>RESERVE SQUAD · OPEN TRIAL</small>
        <h3 id="add-trialist-title">ADD A TRIALIST</h3>
        <label className="market-amount">
          POSITION
          <select
            value={position}
            onChange={(event) => setPosition(event.target.value)}
          >
            {[
              "Goalkeeper",
              "Left back",
              "Right back",
              "Centre back",
              "Defensive midfield",
              "Left midfield",
              "Centre midfield",
              "Attacking midfield",
              "Right midfield",
              "Left wing",
              "Right wing",
              "Centre forward",
              "Striker",
            ].map((option) => (
              <option key={option}>{option}</option>
            ))}
          </select>
        </label>
        <label className="market-amount">
          TRIAL LENGTH
          <input
            max="4"
            min="1"
            onChange={(event) => setMatches(Number(event.target.value))}
            step="1"
            type="range"
            value={matches}
          />
          <span>
            {matches} match{matches === 1 ? "" : "es"}
          </span>
        </label>
        <p>
          Most trialists will have limited ability and no hidden upside. The
          occasional prospect may reward a longer look.
        </p>
        <button
          disabled={processing}
          onClick={async () => {
            await command({
              operation: "add-trialist",
              position,
              trial_matches: matches,
            });
            close();
          }}
        >
          {processing ? "INVITING…" : "INVITE TO TRIAL"}
        </button>
      </section>
    </div>
  );
}

function TrialistRoster({
  trialists,
  processing,
  command,
  showReviewActions = false,
  youthAtCapacity = false,
}: {
  trialists: YouthTrialist[];
  processing: boolean;
  command: (command: Record<string, unknown>) => Promise<void>;
  showReviewActions?: boolean;
  youthAtCapacity?: boolean;
}) {
  const [selectedKey, setSelectedKey] = useState<string | null>(null);
  const selected =
    trialists.find((trialist) => trialist.trialist_key === selectedKey) ?? null;

  async function decide(
    operation: "sign-trialist" | "retain-trialist" | "release-trialist",
  ) {
    if (!selected) return;
    await command({ operation, trialist_key: selected.trialist_key });
    setSelectedKey(null);
  }

  return (
    <>
      <ul className="trialist-roster" aria-label="Players on trial">
        {trialists.length === 0 && (
          <li className="trialist-roster-empty">
            NO PLAYERS CURRENTLY ON TRIAL
          </li>
        )}
        {trialists.map((trialist) => (
          <li key={trialist.trialist_key}>
            <button
              aria-label={`View ${trialist.name} trialist details`}
              onClick={() => setSelectedKey(trialist.trialist_key)}
              type="button"
            >
              <strong>{trialist.name}</strong>
              <span>{trialist.position}</span>
              <span>Age {trialist.age}</span>
              <span>{trialist.country}</span>
              <small>
                {trialist.review_pending
                  ? "REVIEW READY"
                  : `${trialist.trial_matches_remaining} MATCH${trialist.trial_matches_remaining === 1 ? "" : "ES"} LEFT`}
              </small>
            </button>
          </li>
        ))}
      </ul>
      {selected && (
        <div
          className="player-modal-backdrop"
          role="presentation"
          onMouseDown={(event) => {
            if (event.target === event.currentTarget) setSelectedKey(null);
          }}
        >
          <section
            aria-labelledby="trialist-dialog-title"
            aria-modal="true"
            className="transfer-player-detail player-modal trialist-player-modal"
            role="dialog"
          >
            <button
              aria-label={`Close ${selected.name} trialist details`}
              className="detail-close"
              onClick={() => setSelectedKey(null)}
            >
              CLOSE ×
            </button>
            <small>
              {selected.review_pending
                ? "TRIAL REVIEW READY"
                : `${selected.trial_matches_remaining} MATCH${selected.trial_matches_remaining === 1 ? "" : "ES"} REMAINING`}
            </small>
            <h3 id="trialist-dialog-title">{selected.name}</h3>
            <p>
              {selected.position} · Age {selected.age} · {selected.country}
            </p>
            <SkillBreakdown skills={selected.skills} />
            {showReviewActions && selected.review_pending && (
              <div className="trialist-review-actions">
                <button
                  disabled={processing || youthAtCapacity}
                  onClick={() => void decide("sign-trialist")}
                  title={
                    youthAtCapacity
                      ? "The youth squad is already at its limit"
                      : undefined
                  }
                >
                  {youthAtCapacity ? "YOUTH SQUAD FULL" : "SIGN AS YOUTH"}
                </button>
                {selected.trial_matches_remaining > 0 && (
                  <button
                    className="secondary"
                    disabled={processing}
                    onClick={() => void decide("retain-trialist")}
                  >
                    CONTINUE TRIAL
                  </button>
                )}
                <button
                  className="secondary"
                  disabled={processing}
                  onClick={() => void decide("release-trialist")}
                >
                  RELEASE
                </button>
              </div>
            )}
          </section>
        </div>
      )}
    </>
  );
}

function SkillWord({ value }: { value: string }) {
  const level = filledSkillSegments(value);
  return (
    <span className={`skill-word skill-level-${level}`}>
      <strong>{value}</strong>
      <i aria-hidden="true" style={{ "--skill": level } as CSSProperties} />
    </span>
  );
}
function FitnessIndicator({ value }: { value: string }) {
  const level = fitnessLevel(value);
  return (
    <span
      className={`fitness-indicator fitness-risk-${fitnessRisk(value)}`}
      aria-label={`Fitness: ${value}`}
      title={`Fitness: ${value}`}
    >
      <b aria-hidden="true">F:</b>
      <span>
        {Array.from({ length: 6 }, (_, index) => (
          <i
            aria-hidden="true"
            className={index < level ? "filled" : ""}
            key={index}
          />
        ))}
      </span>
    </span>
  );
}
function ConfidenceIndicator({
  value,
  compact = false,
}: {
  value: string;
  compact?: boolean;
}) {
  const level = confidenceLevel(value);
  return (
    <span
      className={`confidence-indicator confidence-level-${level}${compact ? " confidence-indicator-compact" : ""}`}
      aria-label={`Confidence: ${value}`}
      title={`Confidence: ${value}`}
    >
      <b aria-hidden="true">C:</b>
      <span>
        {Array.from({ length: 6 }, (_, index) => (
          <i
            aria-hidden="true"
            className={index < level ? "filled" : ""}
            key={index}
          />
        ))}
      </span>
    </span>
  );
}
function SkillBreakdown({ skills }: { skills: SkillProfile }) {
  return (
    <section className="skill-breakdown" aria-label="Player skills">
      <h4>SKILL BREAKDOWN</h4>
      {Object.entries(skills).map(([name, value]) => {
        const filled = filledSkillSegments(value);
        return (
          <div className="skill-breakdown-row" key={name}>
            <span>{name}</span>
            <span
              className="skill-segments"
              role="img"
              aria-label={`${name}: ${filled} of 10`}
            >
              {Array.from({ length: 10 }, (_, index) => (
                <i
                  aria-hidden="true"
                  className={index < filled ? "filled" : ""}
                  key={index}
                />
              ))}
            </span>
          </div>
        );
      })}
    </section>
  );
}
function ScoutReportView({ report }: { report: ScoutReport }) {
  const abilityBar = (label: string, value: string) => {
    const filled = filledSkillSegments(value);
    return (
      <span
        className="skill-segments scout-ability-segments"
        role="img"
        aria-label={`${label}: ${filled} of 10`}
      >
        {Array.from({ length: 10 }, (_, index) => (
          <i
            aria-hidden="true"
            className={index < filled ? "filled" : ""}
            key={index}
          />
        ))}
      </span>
    );
  };

  return (
    <section className="scout-report" aria-label="Scout report">
      <h4>SCOUT REPORT</h4>
      <div className="scout-report-row">
        <span>CURRENT ABILITY</span>
        {abilityBar("Current ability", report.current_ability)}
      </div>
      {report.potential_ability && report.trend ? (
        <>
          <div className="scout-report-row">
            <span>POTENTIAL ABILITY</span>
            {abilityBar("Potential ability", report.potential_ability)}
          </div>
          <div className="scout-report-row">
            <span>TREND</span>
            <strong
              className={`scout-trend scout-trend-${report.trend.toLowerCase()}`}
            >
              {report.trend === "Up"
                ? "↑"
                : report.trend === "Down"
                  ? "↓"
                  : "→"}{" "}
              {report.trend.toUpperCase()}
            </strong>
          </div>
        </>
      ) : (
        <p className="scout-report-locked">
          LONG-TERM ASSESSMENT AVAILABLE AT AGE 18
        </p>
      )}
      <p className="scout-report-summary">{report.summary}</p>
    </section>
  );
}

function PlayerProfileTabs({
  information,
  contract,
  skills,
  scoutReport,
  transferHistory,
  playerHistory,
  scoutReportAvailable = true,
}: {
  information: ReactNode;
  contract?: ReactNode;
  skills: ReactNode;
  scoutReport: ReactNode;
  transferHistory: ReactNode;
  playerHistory: ReactNode;
  scoutReportAvailable?: boolean;
}) {
  const [activeTab, setActiveTab] = useState<
    | "information"
    | "contract"
    | "skills"
    | "scout-report"
    | "transfer-history"
    | "player-history"
  >("information");
  const tabs: {
    id:
      | "information"
      | "contract"
      | "skills"
      | "scout-report"
      | "transfer-history"
      | "player-history";
    label: string;
    content: ReactNode;
  }[] = [
    { id: "information", label: "INFORMATION", content: information },
    ...(contract === undefined
      ? []
      : [
          {
            id: "contract" as const,
            label: "WAGES / CONTRACT",
            content: contract,
          },
        ]),
    { id: "skills", label: "SKILLS", content: skills },
    { id: "scout-report", label: "SCOUT REPORT", content: scoutReport },
    {
      id: "transfer-history",
      label: "TRANSFER HISTORY",
      content: transferHistory,
    },
    { id: "player-history", label: "PLAYER HISTORY", content: playerHistory },
  ];
  const selected = tabs.find((tab) => tab.id === activeTab) ?? tabs[0];

  return (
    <div className="player-profile-tabs">
      <div
        className={`player-profile-tab-list${contract === undefined ? "" : " has-contract"}`}
        role="tablist"
        aria-label="Player profile sections"
      >
        {tabs.map((tab) => (
          <button
            aria-controls={`player-profile-panel-${tab.id}`}
            aria-disabled={tab.id === "scout-report" && !scoutReportAvailable}
            aria-selected={activeTab === tab.id}
            disabled={tab.id === "scout-report" && !scoutReportAvailable}
            id={`player-profile-tab-${tab.id}`}
            key={tab.id}
            onClick={() => setActiveTab(tab.id)}
            role="tab"
            type="button"
          >
            {tab.label}
          </button>
        ))}
      </div>
      <div
        aria-labelledby={`player-profile-tab-${selected.id}`}
        className="player-profile-tab-panel"
        id={`player-profile-panel-${selected.id}`}
        role="tabpanel"
      >
        {selected.content}
      </div>
    </div>
  );
}

function PlayerProfileDialog({
  name,
  label,
  age,
  information,
  contract,
  skills,
  scoutReport,
  transferHistory,
  playerHistory,
  actions,
  close,
}: {
  name: string;
  label: string;
  age: number;
  information: ReactNode;
  contract?: ReactNode;
  skills: ReactNode;
  scoutReport: ReactNode;
  transferHistory: ReactNode;
  playerHistory: ReactNode;
  actions?: ReactNode;
  close: () => void;
}) {
  return (
    <section
      aria-labelledby="player-profile-dialog-title"
      aria-modal="true"
      className="transfer-player-detail player-modal player-profile-modal"
      role="dialog"
    >
      <button
        autoFocus
        aria-label={`Close ${name} player details`}
        className="detail-close"
        onClick={close}
      >
        CLOSE ×
      </button>
      <small>{label}</small>
      <h3 id="player-profile-dialog-title">{name}</h3>
      {actions && <div className="player-profile-actions">{actions}</div>}
      <PlayerProfileTabs
        contract={contract}
        information={information}
        skills={skills}
        scoutReport={scoutReport}
        scoutReportAvailable={age >= 18}
        transferHistory={transferHistory}
        playerHistory={playerHistory}
      />
    </section>
  );
}
function SeasonSummary({
  statistics,
  position,
}: {
  statistics?: Player["statistics"];
  position: string;
}) {
  if (!statistics) return null;

  return (
    <div className="season-summary">
      <span>
        APPEARANCES <strong>{statistics.appearances ?? 0}</strong>
      </span>
      <span>
        AS SUBSTITUTE <strong>{statistics.substitute_appearances ?? 0}</strong>
      </span>
      {position === "Goalkeeper" ? (
        <span>
          GOALS CONCEDED <strong>{statistics.goals_conceded ?? 0}</strong>
        </span>
      ) : (
        <span>
          GOALS <strong>{statistics.goals ?? 0}</strong>
        </span>
      )}
      {statistics.average_rating_tenths !== undefined && (
        <span>
          AVERAGE RATING{" "}
          <strong>
            {(statistics.average_rating_tenths / 10).toFixed(1)} / 10
          </strong>
        </span>
      )}
      <span>
        YELLOW CARDS <strong>{statistics.yellow_cards ?? 0}</strong>
      </span>
      <span>
        RED CARDS <strong>{statistics.red_cards ?? 0}</strong>
      </span>
    </div>
  );
}
function PlayerDossier({
  player,
  contractPlayer,
  command,
  close,
  actions,
  withdrawalLocked = false,
}: {
  player: Player;
  contractPlayer?: EconomyPlayer;
  command: (
    command: Record<string, unknown>,
    onError?: (message: string) => void,
  ) => Promise<Economy | null>;
  close: () => void;
  actions?: ReactNode;
  withdrawalLocked?: boolean;
}) {
  return (
    <PlayerProfileDialog
      age={player.age}
      actions={actions}
      close={close}
      contract={
        contractPlayer ? (
          <PlayerContractDetails
            command={command}
            player={contractPlayer}
            withdrawalLocked={withdrawalLocked}
          />
        ) : undefined
      }
      information={
        <>
          <dl>
            <div>
              <dt>Position</dt>
              <dd>
                {player.position} · {player.proficiency}
              </dd>
            </div>
            <div>
              <dt>Age</dt>
              <dd>{player.age}</dd>
            </div>
            <div>
              <dt>Country</dt>
              <dd>{player.country}</dd>
            </div>
            <div>
              <dt>Transfer value</dt>
              <dd>
                {displayedPlayerValuation(
                  player.age,
                  money(player.valuation_minor_units),
                )}
              </dd>
            </div>
            <div>
              <dt>Preferred foot</dt>
              <dd>{player.preferred_foot}</dd>
            </div>
            {player.age >= 18 && (
              <div>
                <dt>Skill</dt>
                <dd>
                  <SkillWord value={player.skill} />
                </dd>
              </div>
            )}
            {player.age < 18 && (
              <div>
                <dt>Youth assessment</dt>
                <dd>Overall rating hidden · use the skill bars</dd>
              </div>
            )}
            <div>
              <dt>Fitness</dt>
              <dd>
                <FitnessIndicator value={player.condition} />
              </dd>
            </div>
            <div>
              <dt>Form / confidence</dt>
              <dd>
                {player.form} / {player.confidence}
              </dd>
            </div>
            <div>
              <dt>Role</dt>
              <dd>{player.role}</dd>
            </div>
            {player.suspension_matches > 0 && (
              <div>
                <dt>Suspension</dt>
                <dd>
                  {player.suspension_matches} match
                  {player.suspension_matches === 1 ? "" : "es"} remaining
                </dd>
              </div>
            )}
            {player.international_call_up && (
              <div>
                <dt>Availability</dt>
                <dd>International Call-up · misses next match</dd>
              </div>
            )}
            <div>
              <dt>Contract</dt>
              <dd>{player.contract}</dd>
            </div>
          </dl>
          <SeasonSummary
            position={player.position}
            statistics={player.statistics}
          />
          {assistantFitnessAdvice(player.condition, player.availability) && (
            <p className="assistant-fitness-advice">
              {assistantFitnessAdvice(player.condition, player.availability)}
            </p>
          )}
        </>
      }
      label="PLAYER DOSSIER"
      name={player.name}
      scoutReport={<ScoutReportView report={player.scout_report} />}
      skills={<SkillBreakdown skills={player.skills} />}
      transferHistory={<TransferHistoryTab history={player.transfer_history} />}
      playerHistory={<PlayerHistoryTab history={player.player_history} />}
    />
  );
}

function PlayerContractDetails({
  player,
  command,
  withdrawalLocked = false,
}: {
  player: EconomyPlayer;
  command: (
    command: Record<string, unknown>,
    onError?: (message: string) => void,
  ) => Promise<Economy | null>;
  withdrawalLocked?: boolean;
}) {
  const [submitting, setSubmitting] = useState(false);
  const [feedback, setFeedback] = useState<string | null>(null);
  const [listed, setListed] = useState(player.listed);

  async function toggleTransferListing() {
    if (submitting || player.age < 18) return;

    setFeedback(null);
    if (listed && withdrawalLocked) {
      setFeedback(
        "The chairman will not allow withdrawals until the club is back within its overdraft limit.",
      );

      return;
    }
    setSubmitting(true);
    const withdrawing = listed;
    const updated = await command(
      {
        operation: withdrawing ? "withdraw-listing" : "list-player",
        player_key: player.selection_key,
      },
      setFeedback,
    );
    setSubmitting(false);

    if (updated) {
      setListed(!withdrawing);
      setFeedback(
        withdrawing
          ? `${player.name} has been withdrawn from the transfer list.`
          : `${player.name} has been placed on the transfer list.`,
      );
    }
  }

  return (
    <section
      className="player-contract-details"
      aria-label="Wages and contract"
    >
      <h4>WAGES &amp; CONTRACT</h4>
      <dl>
        <div>
          <dt>Weekly wage</dt>
          <dd>{money(player.contract.weekly_wage_minor_units)} / week</dd>
        </div>
        <div>
          <dt>Contract status</dt>
          <dd>
            {player.retiring_this_season
              ? "Retiring at end of season"
              : player.renewal.expired
                ? "Expired"
                : `${player.contract.games_remaining} game${player.contract.games_remaining === 1 ? "" : "s"} remaining`}
          </dd>
        </div>
        <div>
          <dt>Promised role</dt>
          <dd>{player.contract.promised_role}</dd>
        </div>
        <div>
          <dt>Terms</dt>
          <dd>
            {player.contract.youth_contract
              ? "Youth contract"
              : "Senior contract"}
          </dd>
        </div>
        <div>
          <dt>Transfer status</dt>
          <dd>{listed ? "Transfer listed" : "Not transfer listed"}</dd>
        </div>
      </dl>
      {player.is_owned &&
        (player.age >= 18 ? (
          <button
            disabled={submitting || (listed && withdrawalLocked)}
            onClick={() => void toggleTransferListing()}
          >
            {submitting
              ? "UPDATING…"
              : listed && withdrawalLocked
                ? "CHAIRMAN LISTED · WITHDRAWAL LOCKED"
                : listed
                  ? "WITHDRAW FROM TRANSFER LIST"
                  : "ADD TO TRANSFER LIST"}
          </button>
        ) : (
          <p className="player-contract-note">
            Youth players cannot be placed on the transfer list.
          </p>
        ))}
      {feedback && (
        <p className="player-contract-feedback" role="status">
          {feedback}
        </p>
      )}
    </section>
  );
}

function TransferHistoryTab({
  history,
}: {
  history?: TransferHistoryEntry[] | null;
}) {
  return Array.isArray(history) && history.length > 0 ? (
    <TransferHistoryTable history={history} />
  ) : (
    <p className="empty-state">NO TRANSFER HISTORY RECORDED</p>
  );
}

function PlayerHistoryTab({
  history,
}: {
  history?: PlayerHistoryEntry[] | null;
}) {
  if (!Array.isArray(history) || history.length === 0) {
    return <p className="empty-state">NO COMPLETED SEASON HISTORY RECORDED</p>;
  }

  return (
    <div className="semantic-table player-history-table">
      <table>
        <caption>Player history by season</caption>
        <thead>
          <tr>
            <th>Season</th>
            <th>Club</th>
            <th>Apps</th>
            <th>As sub</th>
            <th>Goals</th>
            <th>Average rating</th>
          </tr>
        </thead>
        <tbody>
          {[...history].reverse().map((entry) => (
            <tr key={`${entry.season}-${entry.club}`}>
              <td>{entry.season}</td>
              <th>{entry.club}</th>
              <td>{entry.appearances}</td>
              <td>{entry.substitute_appearances}</td>
              <td>{entry.goals}</td>
              <td>
                {entry.average_rating_tenths === null
                  ? "—"
                  : (entry.average_rating_tenths / 10).toFixed(1)}
              </td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

function TransferHistoryTable({
  history,
  showPlayer = false,
}: {
  history?: TransferHistoryEntry[] | null;
  showPlayer?: boolean;
}) {
  if (!Array.isArray(history) || history.length === 0) return null;

  return (
    <div className="semantic-table transfer-history-table">
      <table>
        <caption>Transfer history</caption>
        <thead>
          <tr>
            {showPlayer && <th>Player</th>}
            <th>When</th>
            <th>From</th>
            <th>To</th>
            <th>Fee</th>
          </tr>
        </thead>
        <tbody>
          {[...history].reverse().map((entry, index) => (
            <tr
              key={`${entry.player_key}-${entry.season}-${entry.week}-${index}`}
            >
              {showPlayer && <th>{entry.player_name}</th>}
              <td>
                S{entry.season}, W{entry.week}
              </td>
              <td>{entry.from_club}</td>
              <td>{entry.to_club}</td>
              <td>
                {entry.amount_minor_units === 0
                  ? "Free"
                  : money(entry.amount_minor_units)}
                {entry.forced ? " · Chairman sale" : ""}
              </td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

function RecoveryAssistantBriefing({
  players,
  objective,
  apply,
  processing,
}: {
  players: Player[];
  objective: string;
  apply: (plan: RecoveryPlan) => boolean;
  processing: boolean;
}) {
  const plans = useMemo(
    () => buildRecoveryPlans(players, objective),
    [players, objective],
  );
  const [applied, setApplied] = useState<string | null>(null);
  return (
    <section
      className="living-wide recovery-briefing"
      aria-label="Assistant recovery briefing"
    >
      <h2>ASSISTANT'S RECOVERY BRIEFING</h2>
      <p>
        Two starting points for the squad available now. Review the saved draft
        in Team before playing.
      </p>
      <div className="living-grid">
        {plans.map((plan) => (
          <article className="assistant-advice-panel" key={plan.title}>
            <h3>
              {plan.title} ·{" "}
              {plan.formation
                .replace("-standard", " Standard")
                .replace("-dm", " Holding Midfielder")}
            </h3>
            {plan.recommended && (
              <strong>
                Assistant's starting recommendation for this objective
              </strong>
            )}
            <p>{plan.explanation}</p>
            <p>
              {Object.entries(plan.tactics)
                .map(([key, value]) =>
                  tacticLabel(key as keyof TeamTactics, value),
                )
                .join(" · ")}{" "}
              · {plan.mentality}
            </p>
            {plan.keyPlayers.length > 0 && (
              <p>Selected core: {plan.keyPlayers.join(" · ")}</p>
            )}
            {plan.cautions.map((caution) => (
              <p key={caution}>{caution}</p>
            ))}
            <button
              disabled={processing || !plan.canApply}
              onClick={() => {
                if (apply(plan)) setApplied(plan.title);
              }}
            >
              APPLY {plan.title.toUpperCase()} AS SAVED DRAFT
            </button>
          </article>
        ))}
      </div>
      {applied && (
        <p role="status">
          {applied} saved. Individual instructions have been cleared so you can
          review the new setup.
        </p>
      )}
      <p>These are tactical suggestions, not promises of results.</p>
    </section>
  );
}

function AppointmentNewspaper({
  assistantBriefing,
  announcement,
  continueToOffice,
  processing,
}: {
  assistantBriefing: ReactNode;
  announcement: AppointmentAnnouncement;
  continueToOffice: () => void;
  processing: boolean;
}) {
  const publication = publicationForKey(
    `${announcement.club_name}|${announcement.season}|appointment`,
  );
  return (
    <article
      className={`newspaper appointment-newspaper ${publicationClass(publication.tone)}`}
    >
      <header>{publication.masthead}</header>
      <small>
        {publicationStrapline(
          publication,
          `BREAKING NEWS · ${announcement.division.toUpperCase()} · SEASON ${announcement.season}`,
        )}
      </small>
      <h1>{announcement.club_name.toUpperCase()} APPOINT THE GAFFER</h1>
      <p className="newspaper-deck">
        A new era begins at {announcement.club_name} after the board confirmed
        their new manager and the financial package available for the job.
      </p>
      <div className="season-launch-budgets" aria-label="New club finances">
        <span>
          CLUB BALANCE
          <strong>{money(announcement.balance_minor_units)}</strong>
        </span>
        <span>
          TRANSFER BUDGET
          <strong>{money(announcement.transfer_budget_minor_units)}</strong>
        </span>
        <span>
          WEEKLY WAGE BUDGET
          <strong>{money(announcement.wage_budget_minor_units)}</strong>
        </span>
        <span>
          WAGE ROOM AVAILABLE
          <strong>
            {money(announcement.available_wage_budget_minor_units)}/wk
          </strong>
        </span>
      </div>
      {announcement.objective && announcement.objective_detail && (
        <section className="season-launch-interview">
          <h2>THE RECOVERY BRIEF</h2>
          <p>
            <strong>{announcement.objective}</strong>
          </p>
          <p>{announcement.objective_detail}</p>
        </section>
      )}
      {assistantBriefing}
      <section className="season-launch-interview">
        <h2>THE NEW BOSS ARRIVES</h2>
        <blockquote>
          <strong>THE CHAIRMAN</strong>“{announcement.chairman_quote}”
        </blockquote>
        <blockquote>
          <strong>THE MANAGER</strong>
          “It is a proud day. I know the expectations, I know the resources
          available, and I cannot wait to get to work.”
        </blockquote>
        <blockquote>
          <strong>FROM THE TERRACE</strong>“{announcement.fan_quote}”
        </blockquote>
      </section>
      <button disabled={processing} onClick={continueToOffice}>
        {processing ? "SAVING APPOINTMENT…" : "ENTER THE MANAGER'S OFFICE →"}
      </button>
    </article>
  );
}

function SeasonLaunchNewspaper({
  career,
  club,
  economy,
  objective,
  boardConfidence,
  previousSeason,
  continueToPreview,
  continueLabel,
}: {
  career: Career;
  club: Football["club"];
  economy: Economy;
  objective: string;
  boardConfidence: number;
  previousSeason?: LivingCareer["manager"]["history"][number];
  continueToPreview: () => void;
  continueLabel?: string;
}) {
  const story = buildSeasonLaunchStory({
    clubName: club.name,
    division: club.division,
    season: career.season,
    objective,
    boardConfidence,
    previousSeason,
  });
  const payroll =
    economy.finance.budget_review?.weekly_payroll_minor_units ??
    economy.finance.wage_budget_minor_units -
      economy.finance.available_wage_budget_minor_units;

  return (
    <article
      className={`newspaper season-launch-newspaper ${publicationClass(story.publicationTone)}`}
    >
      <header>{story.masthead}</header>
      <small>{story.strapline}</small>
      <h1>{story.headline}</h1>
      <p className="newspaper-deck">{story.deck}</p>
      <div className="season-launch-budgets" aria-label="New season budgets">
        <span>
          TRANSFER WAR CHEST
          <strong>{money(economy.finance.transfer_budget_minor_units)}</strong>
        </span>
        <span>
          WEEKLY WAGE BUDGET
          <strong>{money(economy.finance.wage_budget_minor_units)}</strong>
        </span>
        <span>
          CURRENT WEEKLY PAYROLL
          <strong>{money(payroll)}</strong>
        </span>
      </div>
      <section className="season-launch-interview">
        <h2>THE BIG INTERVIEW</h2>
        <blockquote>
          <strong>THE CHAIRMAN</strong>
          {story.chairmanQuote}
        </blockquote>
        <blockquote>
          <strong>THE MANAGER</strong>
          {story.managerQuote}
        </blockquote>
        <blockquote>
          <strong>FROM THE TERRACE</strong>
          {story.supporterQuote}
        </blockquote>
      </section>
      <button onClick={continueToPreview}>
        {continueLabel ?? "NEXT → MATCH PREVIEW"}
      </button>
    </article>
  );
}

function PreMatchBuildUp({
  fixture,
  clubNameValue,
  players,
  starting,
  recentResults,
  boardConfidence,
  editionKey,
  instantResult,
  kickOff,
  simulate,
  back,
  processing,
}: {
  fixture: Fixture;
  clubNameValue: string;
  players: Player[];
  starting: number[];
  recentResults: ("W" | "D" | "L")[];
  boardConfidence: number;
  editionKey: string;
  instantResult: boolean;
  kickOff: () => void;
  simulate?: () => void;
  back: () => void;
  processing: boolean;
}) {
  const perspective = matchPreviewPerspective(
    fixture.home_club,
    fixture.away_club,
    clubNameValue,
  );
  const previewClubName = perspective.clubName;
  const opponent = perspective.opponent;
  const selected = perspective.neutral
    ? []
    : players.filter((player) => starting.includes(player.selection_key));
  const fixtureClubStrength =
    fixture.home_club === previewClubName
      ? fixture.home_strength
      : fixture.away_strength;
  const fixtureOpponentStrength =
    fixture.home_club === previewClubName
      ? fixture.away_strength
      : fixture.home_strength;
  const clubRating =
    selected.length === 11
      ? Math.round(
          (selected.reduce(
            (total, player) => total + filledSkillSegments(player.skill),
            0,
          ) /
            selected.length) *
            10,
        )
      : Math.round((fixtureClubStrength ?? 150) / 2.55);
  const opponentRating = Math.round((fixtureOpponentStrength ?? 150) / 2.55);
  const formAdjustment = (perspective.neutral ? [] : recentResults).reduce(
    (total, result) => total + (result === "W" ? 2 : result === "L" ? -2 : 0),
    0,
  );
  const homeRating =
    fixture.home_club === previewClubName ? clubRating : opponentRating;
  const awayRating =
    fixture.away_club === previewClubName ? clubRating : opponentRating;
  const managedRatingAdjustment = Math.max(-6, Math.min(6, formAdjustment));
  const adjustedHomeRating =
    homeRating +
    (fixture.home_club === previewClubName ? managedRatingAdjustment : 0);
  const adjustedAwayRating =
    awayRating +
    (fixture.away_club === previewClubName ? managedRatingAdjustment : 0);
  let homeChance = Math.max(
    18,
    Math.min(68, 38 + adjustedHomeRating - adjustedAwayRating),
  );
  let drawChance = Math.max(
    18,
    30 - Math.floor(Math.abs(adjustedHomeRating - adjustedAwayRating) / 3),
  );
  let awayChance = 100 - homeChance - drawChance;
  const overconfidentFavourite =
    selected.length === 11 &&
    selected.every((player) => player.confidence === "Over-confident") &&
    clubRating > opponentRating;
  if (overconfidentFavourite) {
    drawChance = 16;
    if (fixture.home_club === clubNameValue) {
      homeChance = 74;
      awayChance = 10;
    } else {
      homeChance = 10;
      awayChance = 74;
    }
  }
  const clubChance =
    fixture.home_club === previewClubName ? homeChance : awayChance;
  const opponentChance =
    fixture.home_club === previewClubName ? awayChance : homeChance;
  const story = buildMatchPreview({
    clubName: previewClubName,
    opponent,
    competition: fixture.competition,
    clubChance,
    opponentChance,
    recentResults: perspective.neutral ? [] : recentResults,
    boardConfidence: perspective.neutral ? 50 : boardConfidence,
    editionKey,
    overconfidentFavourite,
    competitionRound: fixture.round,
    competitionLeg: fixture.leg,
    neutralFinal: perspective.neutral && fixture.watchable_final === true,
  });
  const stage = matchStageLabel(fixture.competition, fixture.round);
  return (
    <article
      className={`newspaper pre-match-newspaper ${publicationClass(story.publicationTone)}`}
    >
      <header>{story.masthead}</header>
      <small>{story.strapline}</small>
      <p className="newspaper-match-context">
        <strong>{fixture.competition}</strong>
        <span aria-hidden="true">◆</span>
        <strong>{stage}</strong>
      </p>
      <h1>{story.headline}</h1>
      <h2>
        {fixture.home_club} v {fixture.away_club}
      </h2>
      <p className="newspaper-deck">{story.deck}</p>
      <div className="match-odds" aria-label="Illustrative fractional odds">
        {[
          ["HOME", fixture.home_club, homeChance],
          ["DRAW", "The draw", drawChance],
          ["AWAY", fixture.away_club, awayChance],
        ].map(([outcome, name, chance]) => (
          <span key={String(outcome)}>
            <small>{outcome}</small>
            <b>{name}</b>
            <strong>{fractionalOdds(Number(chance))}</strong>
          </span>
        ))}
      </div>
      <div className="preview-columns">
        <p>{story.formLine}</p>
        <p>{story.boardLine}</p>
        <p>{story.supporterLine}</p>
      </div>
      <p className="odds-note">
        Forecast prices are illustrative and based on selection strength, recent
        form and home advantage.
      </p>
      <div className="pre-match-actions">
        <button disabled={processing} onClick={back}>
          CHANGE TEAM
        </button>
        <button disabled={processing} onClick={kickOff}>
          {processing
            ? "CONFIRMING TEAMS…"
            : instantResult
              ? "NEXT >> MATCH >>"
              : "NEXT >> LINE UPS >>"}
        </button>
        {simulate && (
          <button disabled={processing} onClick={simulate}>
            {processing ? "SIMULATING…" : "CONTINUE → SIMULATE GAME"}
          </button>
        )}
      </div>
    </article>
  );
}

function LineupPreview({
  report,
  clubDivisions,
  startMatch,
}: {
  report: MatchReport;
  clubDivisions: ClubDivisionLookup;
  startMatch: () => void;
}) {
  const teams = [
    {
      name: report.home_club,
      division: clubDivisions[report.home_club],
      players: report.lineups.home,
    },
    {
      name: report.away_club,
      division: clubDivisions[report.away_club],
      players: report.lineups.away,
    },
  ];
  const stage = matchStageLabel(report.competition, report.competition_round);
  return (
    <article className="lineup-preview">
      <WindowTitle number="MATCH" title="Confirmed teamsheets" />
      <header>
        <small>THE TEAMS ARE IN</small>
        <h1>
          <ColouredClubName
            name={report.home_club}
            division={clubDivisions[report.home_club]}
          />{" "}
          v{" "}
          <ColouredClubName
            name={report.away_club}
            division={clubDivisions[report.away_club]}
          />
        </h1>
        <p className="lineup-preview-context">
          <strong>{report.competition}</strong>
          <span aria-hidden="true">◆</span>
          <strong>{stage}</strong>
        </p>
      </header>
      <div className="lineup-preview-grid">
        {teams.map((team) => (
          <section key={team.name}>
            <p
              className={`lineup-team-division ${divisionColourClass(team.division)}`.trim()}
            >
              {team.division ?? "DIVISION UNCONFIRMED"}
            </p>
            <h2>
              <ColouredClubName name={team.name} division={team.division} />
            </h2>
            <table className="semantic-table">
              <thead>
                <tr>
                  <th scope="col">#</th>
                  <th scope="col">Player</th>
                  <th scope="col">Pos</th>
                  <th scope="col">Rating</th>
                </tr>
              </thead>
              <tbody>
                {team.players.map((player, index) => (
                  <tr key={`${team.name}-${player.name}`}>
                    <td>{index + 1}</td>
                    <th scope="row">{player.name}</th>
                    <td>
                      {positionShorthand(
                        player.assigned_role ?? player.position,
                      )}
                    </td>
                    <td>
                      {player.age < 18 ? (
                        <span className="youth-rating-hidden">SKILLS ONLY</span>
                      ) : (
                        <SkillWord value={player.rating} />
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </section>
        ))}
      </div>
      <button className="lineup-start-match" onClick={startMatch}>
        START MATCH ▶
      </button>
    </article>
  );
}

function NewspaperResult({
  report,
  clubNameValue,
  clubDivisions,
  recentResults,
  boardConfidence,
  competitionExpectation,
  editionKey,
  tablePosition,
}: {
  report: MatchReport;
  clubNameValue: string;
  clubDivisions: ClubDivisionLookup;
  recentResults: ("W" | "D" | "L")[];
  boardConfidence: number;
  competitionExpectation: string | null;
  editionKey: string;
  tablePosition: CurrentTablePosition | null;
}) {
  const perspective = matchCoveragePerspective(
    report.home_club,
    report.away_club,
    clubNameValue,
    report.cup_winner,
  );
  const { isHome, managedClubInFixture } = perspective;
  const forGoals = isHome ? report.home_goals : report.away_goals;
  const againstGoals = isHome ? report.away_goals : report.home_goals;
  const opponent = perspective.opponent;
  const aggregateFor = report.aggregate
    ? isHome
      ? report.aggregate.team_b
      : report.aggregate.team_a
    : null;
  const aggregateAgainst = report.aggregate
    ? isHome
      ? report.aggregate.team_a
      : report.aggregate.team_b
    : null;
  const seasonContext = managedClubInFixture
    ? reconcileTitleRaceContext(report.season_narrative?.context, tablePosition)
    : null;
  const result =
    forGoals > againstGoals ? "win" : forGoals < againstGoals ? "loss" : "draw";
  const chairmanStatement = !managedClubInFixture
    ? null
    : seasonContext?.kind === "champions"
      ? seasonContext.championship_clinched_now
        ? `${clubNameValue} are champions. This is a magnificent achievement for the manager, the players and every supporter.`
        : "The title has already been secured, and the champions must maintain the standards that carried them to it."
      : seasonContext?.kind === "title-race" &&
          tablePosition?.position === 1 &&
          seasonContext.points_gap >= 10
        ? result === "win"
          ? "The team have strengthened an already commanding position, but the title must still be finished properly."
          : result === "loss"
            ? "The setback is disappointing, but our commanding lead means the title remains firmly in our hands."
            : "Two points were dropped, but our commanding lead leaves us firmly in control of the title race."
        : report.season_narrative?.chairman_statement;
  const dressingRoomReaction = !managedClubInFixture
    ? null
    : seasonContext?.kind === "champions"
      ? seasonContext.championship_clinched_now
        ? "Jubilant players celebrated becoming league champions together before dedicating the title to the supporters."
        : "The champions remain determined to finish their title-winning season with the authority expected of them."
      : report.season_narrative?.dressing_room_reaction;
  const story = buildNewspaperStory({
    clubName: perspective.clubName,
    opponent,
    competition: report.competition,
    competitionRound: report.competition_round,
    goalsFor: forGoals,
    goalsAgainst: againstGoals,
    recentResults: managedClubInFixture ? recentResults : [],
    boardConfidence: managedClubInFixture ? boardConfidence : 50,
    competitionExpectation: managedClubInFixture
      ? competitionExpectation
      : null,
    manOfTheMatch: report.man_of_the_match.player_name,
    editionKey,
    leaguePosition: managedClubInFixture
      ? (report.final_league_position ?? tablePosition?.position)
      : null,
    divisionName: managedClubInFixture
      ? tablePosition?.division
      : clubDivisions[perspective.clubName],
    opponentDivision: clubDivisions[opponent],
    cupFinal: report.cup_final,
    cupWinner: report.cup_winner,
    cupProgression: report.cup_progression,
    competitionLeg: report.competition_leg,
    aggregateFor,
    aggregateAgainst,
    tieResolvedBy: report.tie_resolved_by,
    decidedByPenalties:
      report.penalties !== null && report.penalties !== undefined,
    penaltyWinner:
      report.penalties?.winner === "home"
        ? report.home_club
        : report.penalties?.winner === "away"
          ? report.away_club
          : null,
    finalLeagueGame: managedClubInFixture && report.final_league_game,
    expectedLeaguePosition: managedClubInFixture
      ? report.expected_league_position
      : null,
    divisionSize: managedClubInFixture ? report.division_size : null,
    relegationPlaces: managedClubInFixture ? report.relegation_places : null,
    strengthDifference:
      (isHome
        ? (report.home_team_strength ?? 0)
        : (report.away_team_strength ?? 0)) -
      (isHome
        ? (report.away_team_strength ?? 0)
        : (report.home_team_strength ?? 0)),
    seasonContext,
    chairmanStatement,
    dressingRoomReaction,
  });
  const dismissalStory = report.manager_news?.find(
    (item) => item.type === "dismissal" && item.player_manager === true,
  );
  const boardReview =
    !dismissalStory && managedClubInFixture ? report.board_review : null;
  return (
    <article
      className={`newspaper result-newspaper ${publicationClass(story.publicationTone)}${dismissalStory ? " newspaper-dismissal" : ""}`}
    >
      <header>{story.masthead}</header>
      <small>
        {dismissalStory
          ? "MANAGERIAL CRISIS · SPECIAL EDITION"
          : story.strapline}
      </small>
      <h1>{dismissalStory?.headline ?? story.headline}</h1>
      <h2>
        {report.home_club} {report.home_goals}–{report.away_goals}{" "}
        {report.away_club}
      </h2>
      <p className="newspaper-deck">{dismissalStory?.detail ?? story.deck}</p>
      <div className="newspaper-context" aria-label="Editorial context">
        {managedClubInFixture && <span>FORM: {story.formLine}</span>}
        {managedClubInFixture && <span>BOARD: {story.boardMood}</span>}
        {managedClubInFixture && story.tableLine && (
          <span>TABLE: {story.tableLine}</span>
        )}
        {story.raceLine && (
          <span>
            {managedClubInFixture ? (story.contextLabel ?? "SEASON") : "FINAL"}:{" "}
            {story.raceLine}
          </span>
        )}
      </div>
      {story.leaderPhrase && (
        <p className="newspaper-leader-line">{story.leaderPhrase}</p>
      )}
      {boardReview && (
        <aside className="manager-news" aria-label="Boardroom update">
          <small>BOARDROOM</small>
          <h3>
            {boardReview.stage === "backed"
              ? "Full vote of confidence"
              : boardReview.stage === "deferred"
                ? "Board review"
                : boardReview.stage === "cleared"
                  ? "Board backs manager after review"
                  : "Manager faces board review"}
          </h3>
          <p>
            {boardReview.detail.replace(
              "Victory has earned a stay of execution. ",
              "",
            )}
          </p>
        </aside>
      )}
      <div className="newspaper-reactions">
        {!boardReview &&
          (dismissalStory?.board_quote ?? story.chairmanQuote) && (
            <blockquote className="chairman-quote">
              {dismissalStory
                ? `“${dismissalStory.board_quote}” — The Board`
                : story.chairmanQuote}
            </blockquote>
          )}
        {story.dressingRoomQuote && !dismissalStory && (
          <blockquote className="dressing-room-quote">
            {story.dressingRoomQuote}
          </blockquote>
        )}
        {(dismissalStory?.fan_quote ?? story.fanQuote) && (
          <blockquote className="supporter-quote">
            {dismissalStory
              ? `“${dismissalStory.fan_quote}” — Supporters' spokesperson`
              : story.fanQuote}
          </blockquote>
        )}
      </div>
      {report.manager_news
        ?.filter((item) => !item.player_manager)
        .map((item) => (
          <aside
            className={`manager-news manager-news-${item.type}`}
            key={`${item.type}-${item.club_name}-${item.manager_name}`}
          >
            <small>MANAGER DESK · {item.type.toUpperCase()}</small>
            <h3>{item.headline}</h3>
            <p>{item.detail}</p>
            {item.type === "dismissal" && (
              <strong>{item.club_name.toUpperCase()} VACANCY NOW OPEN</strong>
            )}
          </aside>
        ))}
    </article>
  );
}

function PostMatchLeagueTable({
  division,
  managedClub,
  chairmanObjective,
}: {
  division: Football["divisions"][number] | undefined;
  managedClub: string;
  chairmanObjective: string;
}) {
  return (
    <article className="post-match-league-table">
      <header>
        <p>THE GAFFER · LATEST STANDINGS</p>
        <h1>{division?.name ?? "League table"}</h1>
      </header>
      <aside className="post-match-objective">
        <small>CHAIRMAN&apos;S OBJECTIVE</small>
        <strong>{chairmanObjective}</strong>
      </aside>
      {division ? (
        <div
          className={`semantic-table league-table${division.name === "Euro Super League" ? " league-table-super-league" : ""}`}
        >
          <table>
            <caption>Table after the latest league fixture</caption>
            <thead>
              <tr>
                <th>Pos</th>
                <th>Club</th>
                <th>P</th>
                <th>W</th>
                <th>D</th>
                <th>L</th>
                <th>GF</th>
                <th>GA</th>
                <th>GD</th>
                <th>Pts</th>
              </tr>
            </thead>
            <tbody>
              {division.table.map((row, index) => (
                <tr
                  key={row.club_name}
                  className={
                    row.club_name === managedClub ? "my-club" : undefined
                  }
                >
                  <td>{index + 1}</td>
                  <th>
                    <ColouredClubName
                      name={row.club_name}
                      division={division.name}
                    />
                  </th>
                  <td>{row.played}</td>
                  <td>{row.won}</td>
                  <td>{row.drawn}</td>
                  <td>{row.lost}</td>
                  <td>{row.goals_for}</td>
                  <td>{row.goals_against}</td>
                  <td>{row.goals_for - row.goals_against}</td>
                  <td>{row.points}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      ) : (
        <p className="empty-state">LEAGUE TABLE UNAVAILABLE</p>
      )}
    </article>
  );
}

function PostMatchEuropeanResults({
  competition,
  report,
  managedClub,
  clubDivisions,
}: {
  competition: CompetitionDetail | undefined;
  report: MatchReport;
  managedClub: string;
  clubDivisions: ClubDivisionLookup;
}) {
  return (
    <article className="post-match-european-results">
      <header>
        <p>THE GAFFER · EUROPEAN ROUND-UP</p>
        <h1>{report.competition}</h1>
        <strong>
          {report.home_club} {report.home_goals}–{report.away_goals}{" "}
          {report.away_club}
        </strong>
      </header>
      {competition ? (
        <CompetitionResults
          competition={competition}
          managedClub={managedClub}
          clubDivisions={clubDivisions}
          date={
            report.fixture_date ??
            competition.fixtures.find(
              (fixture) => fixture.fixture_index === report.fixture_index,
            )?.date
          }
          compact
        />
      ) : (
        <p className="empty-state">EUROPEAN RESULTS ARE BEING CONFIRMED</p>
      )}
    </article>
  );
}

function SeasonReview({
  review,
  showMovements,
}: {
  review: NonNullable<MatchReport["season_review"]>;
  showMovements: boolean;
}) {
  const outcome = review.champion
    ? `Champions of ${review.division}`
    : review.promoted
      ? `Promoted from ${review.division}`
      : review.relegated
        ? `Relegated from ${review.division}`
        : `${ordinal(review.position)} in ${review.division}`;
  const honours = review.honours?.length
    ? review.honours.join(" · ")
    : "No trophies";
  const movements = review.movements ?? [];

  if (showMovements) {
    return (
      <article className="weekly-finance-report season-movement-report">
        <header>
          <p>THE GAFFER · END OF SEASON</p>
          <h1>Promotions &amp; relegations</h1>
          <span>Confirmed league movement for Season {review.season}</span>
        </header>
        <div className="season-movement-grid">
          {movements.map((division) => (
            <article key={division.division}>
              <h2>{division.division}</h2>
              <div>
                <section>
                  <small>PROMOTED</small>
                  {division.promoted.length > 0 ? (
                    <ul>
                      {division.promoted.map((club) => (
                        <li key={`${club.club_name}-${club.destination}`}>
                          <strong>{club.club_name}</strong>
                          <span>→ {club.destination}</span>
                        </li>
                      ))}
                    </ul>
                  ) : (
                    <p>—</p>
                  )}
                </section>
                <section>
                  <small>RELEGATED</small>
                  {division.relegated.length > 0 ? (
                    <ul>
                      {division.relegated.map((club) => (
                        <li key={`${club.club_name}-${club.destination}`}>
                          <strong>{club.club_name}</strong>
                          <span>→ {club.destination}</span>
                        </li>
                      ))}
                    </ul>
                  ) : (
                    <p>—</p>
                  )}
                </section>
              </div>
            </article>
          ))}
        </div>
      </article>
    );
  }

  return (
    <article className="weekly-finance-report season-review-report">
      <header>
        <p>THE GAFFER · END OF SEASON</p>
        <h1>Season {review.season} review</h1>
      </header>
      <div className="weekly-finance-summary">
        <span>
          Club <strong>{review.club_name}</strong>
        </span>
        <span>
          League campaign <strong>{outcome}</strong>
        </span>
        <span>
          Points <strong>{review.points ?? "—"}</strong>
        </span>
        <span>
          Honours <strong>{honours}</strong>
        </span>
        <span>
          FA Cup <strong>{cupSeasonLabel(review.fa_cup)}</strong>
        </span>
        <span>
          League Cup
          <strong>{cupSeasonLabel(review.league_cup)}</strong>
        </span>
      </div>
      <section className="season-career-recap">
        <h2>Career recap</h2>
        {review.club_reputation_change && (
          <p>
            CLUB REPUTATION · {review.club_reputation_change.from} →{" "}
            {review.club_reputation_change.to}
          </p>
        )}

        <p>
          BOARD OBJECTIVES ·{" "}
          {review.board_objectives?.length
            ? review.board_objectives
                .map((objective) => `${objective.label} (${objective.status})`)
                .join(" · ")
            : "No detailed objectives recorded"}
        </p>
        <p>
          JOB RECORD ·{" "}
          {review.job_changes?.length
            ? review.job_changes.map((job) => job.club_name).join(" → ")
            : review.club_name}
        </p>
        <p>
          NEXT CHALLENGE ·{" "}
          {review.relegated
            ? "Rebuild after relegation"
            : review.promoted
              ? "Prepare the squad for a higher division"
              : review.champion
                ? "Defend the title and strengthen for the next campaign"
                : "Improve on this league position next season"}
        </p>
      </section>
      <section
        className="season-launch-budgets"
        aria-label="Next season budgets"
      >
        <span>
          SEASON {review.next_season} TRANSFER BUDGET
          <strong>{money(review.transfer_budget_minor_units)}</strong>
        </span>
        <span>
          SEASON {review.next_season} WAGE BUDGET
          <strong>{money(review.wage_budget_minor_units)}/week</strong>
        </span>
      </section>
    </article>
  );
}

function WeeklyFinanceResult({ report }: { report: WeeklyFinanceReport }) {
  const movement = report.closingBalance - report.openingBalance;
  return (
    <article className="weekly-finance-report">
      <header>
        <p>THE GAFFER · WEEKLY ACCOUNTS</p>
        <h1>Cash-flow report</h1>
      </header>
      <div className="weekly-finance-summary">
        <span>
          Opening balance <strong>{money(report.openingBalance)}</strong>
        </span>
        <span>
          Weekly movement
          <strong className={movement >= 0 ? "positive" : "negative"}>
            {movement > 0 ? "+" : ""}
            {money(movement)}
          </strong>
        </span>
        <span>
          Closing balance <strong>{money(report.closingBalance)}</strong>
        </span>
        <span>
          Wage budget <strong>{money(report.wageBudget)}/week</strong>
        </span>
        <span>
          Transfer budget <strong>{money(report.transferBudget)}</strong>
        </span>
        <span>
          Actual wages <strong>{money(report.actualWages)}/week</strong>
        </span>
        <span>
          {report.wageVariance >= 0 ? "Under wage budget" : "Over wage budget"}
          <strong
            className={report.wageVariance >= 0 ? "positive" : "negative"}
          >
            {money(Math.abs(report.wageVariance))}/week
          </strong>
        </span>
      </div>
      {report.chairmanWarning && (
        <p className="finance-warning">
          CHAIRMAN&apos;S WARNING · {report.chairmanWarning}
        </p>
      )}
      <div className="weekly-finance-lines">
        {report.entries.map((entry) => (
          <div key={`${entry.tick}-${entry.category}`}>
            <span>{entry.description}</span>
            <strong
              className={
                entry.amount_minor_units >= 0 ? "positive" : "negative"
              }
            >
              {entry.amount_minor_units > 0 ? "+" : ""}
              {money(entry.amount_minor_units)}
            </strong>
          </div>
        ))}
      </div>
    </article>
  );
}

function MatchDebrief({ report }: { report: MatchDebriefReport }) {
  const rows =
    report.statistics?.home && report.statistics.away
      ? matchStatisticRows(report.statistics)
      : [];
  const lineupNames = {
    [report.home_club]: new Set(
      report.lineups.home.map((player) => player.name),
    ),
    [report.away_club]: new Set(
      report.lineups.away.map((player) => player.name),
    ),
  };
  const ratingsFor = (club: string) =>
    (report.ratings ?? [])
      .filter(
        (rating) =>
          rating.club_name === club ||
          (!rating.club_name && lineupNames[club].has(rating.player_name)),
      )
      .sort((left, right) => right.rating_tenths - left.rating_tenths);
  const aggregateHome = report.aggregate_context
    ? report.aggregate_context.first_leg_away + report.home_goals
    : null;
  const aggregateAway = report.aggregate_context
    ? report.aggregate_context.first_leg_home + report.away_goals
    : null;

  return (
    <section className="full-time-statistics" aria-labelledby="full-time-title">
      <header>
        <h2 id="full-time-title">Match summary</h2>
        <p>
          {report.home_club} <strong>{report.home_goals}</strong>
          <span>–</span>
          <strong>{report.away_goals}</strong> {report.away_club}
        </p>
        {aggregateHome !== null && aggregateAway !== null && (
          <p className="full-time-aggregate">
            AGGREGATE · {report.home_club} {aggregateHome}–{aggregateAway}{" "}
            {report.away_club}
          </p>
        )}
        {(report.resolution?.extra_time_played ||
          report.resolution?.decided_by_penalties) && (
          <p className="full-time-resolution">
            {report.resolution.extra_time_played ? "AFTER EXTRA TIME" : ""}
            {report.resolution.decided_by_penalties && report.penalties
              ? ` · ${report.home_club} ${report.penalties.home}–${report.penalties.away} ${report.away_club} ON PENALTIES`
              : ""}
          </p>
        )}
      </header>
      <div className="statistics-team-headings" aria-hidden="true">
        <strong>{report.home_club}</strong>
        <span>MATCH STATS</span>
        <strong>{report.away_club}</strong>
      </div>
      <dl className="match-statistics-table">
        {rows.map((row) => (
          <div key={row.key} className={`statistic-row statistic-${row.key}`}>
            <dd>{row.home}</dd>
            <dt>{row.label}</dt>
            <dd>{row.away}</dd>
          </div>
        ))}
      </dl>
      <div className="full-time-ratings">
        {[report.home_club, report.away_club].map((club) => (
          <section key={club}>
            <h2>{club} ratings</h2>
            {ratingsFor(club).map((rating) => (
              <div key={rating.player_name}>
                <span>{rating.player_name}</span>
                <strong>{(rating.rating_tenths / 10).toFixed(1)}</strong>
              </div>
            ))}
          </section>
        ))}
      </div>
      <p id="full-time-man-of-the-match" className="full-time-mom">
        MAN OF THE MATCH · {report.man_of_the_match.player_name} ·{" "}
        {(report.man_of_the_match.rating_tenths / 10).toFixed(1)}
      </p>
    </section>
  );
}

function ComputerTransferRoundup({
  transfers,
}: {
  transfers: ComputerTransfer[];
}) {
  return (
    <article className="weekly-finance-report computer-transfer-report">
      <header>
        <p>THE GAFFER · TRANSFER ROUND-UP</p>
        <h1>Moves around the leagues</h1>
      </header>
      <p className="computer-transfer-intro">The latest transfer updates.</p>
      <div className="computer-transfer-list">
        {transfers.map((transfer, index) => (
          <article
            key={`${transfer.player_name}-${transfer.from_club}-${transfer.to_club}-${index}`}
          >
            <small>{transfer.position}</small>
            <strong>{transfer.player_name}</strong>
            <span>
              {transfer.from_club} → {transfer.to_club}
            </span>
          </article>
        ))}
      </div>
    </article>
  );
}

function RoutineDecisions({
  economy,
  living,
  formation,
  economyCommand,
  livingCommand,
  processing,
}: {
  economy: Economy;
  living: LivingCareer;
  formation: string;
  processing: boolean;
  economyCommand: (
    command: Record<string, unknown>,
    onError?: (message: string) => void,
  ) => Promise<Economy | null>;
  livingCommand: (command: Record<string, unknown>) => Promise<void>;
}) {
  const renewals = economy.squad_contracts.filter(
    (player) => player.is_owned && player.age >= 18 && player.renewal.expired,
  );
  const trialists = living.youth.trialists.filter(
    (player) => player.review_pending,
  );
  return (
    <section aria-label="Club decisions" className="routine-decisions">
      <WindowTitle number="10" title="Club decisions" />
      <p>
        {renewals.length} expired contracts · {trialists.length} academy
        reviews. Each decision is yours; nothing is agreed automatically.
      </p>
      <fieldset disabled={processing} className="routine-decision-group">
        {renewals.length > 0 ? (
          <Market
            decisionsOnly
            economy={{ ...economy, squad_contracts: renewals }}
            command={economyCommand}
            processing={processing}
            section="contracts"
            setSection={() => {}}
            returnToOffice={() => {}}
            formation={formation}
          />
        ) : (
          <p>No expired contracts to review.</p>
        )}
      </fieldset>
      <fieldset disabled={processing} className="routine-decision-group">
        <TrialistReview
          trialists={trialists}
          processing={processing}
          command={livingCommand}
          youthAtCapacity={
            living.youth.under_18_count >= living.youth.under_18_limit
          }
        />
      </fieldset>
    </section>
  );
}

function TrialistReview({
  trialists,
  youthAtCapacity,
  processing,
  command,
}: {
  trialists: YouthTrialist[];
  youthAtCapacity: boolean;
  processing: boolean;
  command: (command: Record<string, unknown>) => Promise<void>;
}) {
  return (
    <article className="assistant-squad-report trialist-review">
      <header>
        <p>FROM: RESERVE TEAM STAFF · CONFIDENTIAL</p>
        <h1>Trialist review</h1>
        <p>
          Only skill bars are available. Overall ability and long-term potential
          remain hidden until the player reaches senior age.
        </p>
      </header>
      {trialists.length === 0 ? (
        <p className="assistant-clear">All trialist decisions are complete.</p>
      ) : (
        <TrialistRoster
          command={command}
          processing={processing}
          showReviewActions
          trialists={trialists}
          youthAtCapacity={youthAtCapacity}
        />
      )}
    </article>
  );
}

function AssistantSquadReport({
  savedReport: report,
  match,
  showMatchSummary = true,
}: {
  savedReport: SavedAssistantReport | null;
  match?: MatchDebriefReport | null;
  showMatchSummary?: boolean;
}) {
  if (!report) {
    return (
      <>
        <WindowTitle number="08" title="Assistant report" />
        <div className="empty-state">NO ASSISTANT REPORT YET</div>
      </>
    );
  }
  const matchSummary = match ?? report.match;
  return (
    <article className="assistant-squad-report">
      <header>
        <p>FROM: ASSISTANT MANAGER · CONFIDENTIAL</p>
        <h1>Assistant report</h1>
        <p>Fitness, injuries, confidence and performance briefing</p>
      </header>
      {showMatchSummary && matchSummary && (
        <MatchDebrief report={matchSummary} />
      )}
      <section>
        <h2>Injury room</h2>
        {report.injuries.length === 0 ? (
          <p className="assistant-clear">No players are currently injured.</p>
        ) : (
          <ul>
            {report.injuries.map((player) => (
              <li key={player.name}>
                <strong>{player.name}</strong>
                <span>{player.position} · unavailable</span>
              </li>
            ))}
          </ul>
        )}
      </section>
      <section>
        <h2>Fitness watch</h2>
        {report.fitnessConcerns.length === 0 ? (
          <p className="assistant-clear">
            The available squad are in good physical condition.
          </p>
        ) : (
          <ul>
            {report.fitnessConcerns.map((player) => (
              <li key={player.name}>
                <strong>{player.name}</strong>
                <div className="assistant-fitness-detail">
                  <small>{player.position}</small>
                  <FitnessIndicator value={player.condition} />
                </div>
              </li>
            ))}
          </ul>
        )}
      </section>
      <section>
        <h2>{report.confidenceHeadline}</h2>
        <p>{report.confidenceDetail}</p>
      </section>
      <section>
        <h2>{report.performanceHeadline}</h2>
        <p>{report.performanceDetail}</p>
      </section>
      {report.tacticalFeedback && (
        <section className="assistant-advice-panel">
          <h2>Tactical debrief</h2>
          <p>
            My reading of the last match — useful guidance, but judgement rather
            than fact.
          </p>
          <div>
            <article>
              <small>WHAT WORKED</small>
              <ul>
                {report.tacticalFeedback.worked.map((item) => (
                  <li key={item}>{item}</li>
                ))}
              </ul>
            </article>
            <article>
              <small>WHAT TO REVIEW</small>
              <ul>
                {report.tacticalFeedback.review.map((item) => (
                  <li key={item}>{item}</li>
                ))}
              </ul>
            </article>
          </div>
        </section>
      )}
      {(report.poorForm ?? []).length > 0 && (
        <section className="assistant-advice-panel">
          <h2>Players trending below standard</h2>
          <p>Based only on players who featured in the last 3–4 matches.</p>
          <div>
            {(report.poorForm ?? []).map((player) => (
              <article key={player.name}>
                <small>{player.matches}-MATCH TREND</small>
                <h3>{player.name}</h3>
                <p>
                  Average rating {(player.averageRatingTenths / 10).toFixed(1)}.
                  Consider a rest, role change or closer review.
                </p>
              </article>
            ))}
          </div>
        </section>
      )}
      <AssistantAdvicePanel needs={report.squadNeeds} />
      <blockquote>
        Assistant&apos;s recommendation · {report.recommendation}
      </blockquote>
    </article>
  );
}

function AssistantAdvicePanel({ needs }: { needs: SquadNeed[] }) {
  return (
    <section className="assistant-advice-panel">
      <h2>Where to strengthen</h2>
      <p>Assistant manager&apos;s assessment of squad depth and quality.</p>
      <div>
        {needs.map((need) => (
          <article key={need.area}>
            <small>{need.urgency.toUpperCase()}</small>
            <h3>{need.area}</h3>
            <p>{need.detail}</p>
          </article>
        ))}
      </div>
    </section>
  );
}

type TeamSelectionDragState = {
  player: Player;
  pointerId: number;
  startX: number;
  startY: number;
  x: number;
  y: number;
  dragging: boolean;
};

function TeamSelection({
  players,
  starting,
  bench,
  assign,
  assignSubstitute,
  toggleSubstitute,
  autoSelect,
  formation,
  setFormation,
  tactics,
  setTactics,
  individualTactics,
  setIndividualTactics,
  opponent,
  playback,
  setPlayback,
  saveDraft,
  play,
  playDisabled,
}: {
  players: Player[];
  starting: number[];
  bench: number[];
  assign: (player: Player, slotIndex: number) => void;
  assignSubstitute: (player: Player, slotIndex: number) => void;
  toggleSubstitute: (player: Player) => void;
  autoSelect: () => void;
  formation: string;
  setFormation: (value: string) => void;
  tactics: TeamTactics;
  setTactics: (value: TeamTactics) => void;
  individualTactics: IndividualTactics;
  setIndividualTactics: (value: IndividualTactics) => void;
  opponent: string;
  playback: ReturnType<typeof savedPlaybackMode>;
  setPlayback: (value: ReturnType<typeof savedPlaybackMode>) => void;
  saveDraft: () => void;
  play: () => void;
  playDisabled: boolean;
}) {
  const [pendingSlot, setPendingSlot] = useState<number | null>(null);
  const [activeSlot, setActiveSlot] = useState(0);
  const [candidate, setCandidate] = useState<Player | null>(null);
  const [placementPlayer, setPlacementPlayer] = useState<Player | null>(null);
  const [placementMessage, setPlacementMessage] = useState(
    "Choose a player then a shirt, or choose a shirt then a player. For the bench, choose the player first.",
  );
  const dragStateRef = useRef<TeamSelectionDragState | null>(null);
  const [dragState, setDragState] = useState<TeamSelectionDragState | null>(
    null,
  );
  const slots = formationSlots(formation);
  const formationPlayers = playersInFormationOrder(players, starting);
  const selected = formationPlayers.filter(
    (player): player is Player => player !== undefined,
  );
  const unsuitablePlayers = formationPlayers.filter(
    (player, index) =>
      player !== undefined &&
      positionSuitability(
        player.position,
        slots[index]?.role ?? "Goalkeeper",
        formation,
        player.selection_key,
        player.skill,
      ) === "Unsuitable",
  ).length;
  const confidenceAdvice = assistantConfidenceAdvice(selected);
  const orderedPlayers = orderSelectionPlayers(players);
  const substitutePlayers = bench
    .map((key) => players.find((player) => player.selection_key === key))
    .filter((player): player is Player => player !== undefined);
  const issues = lineupIssues(players, starting, bench, formation);
  const valid = issues.length === 0;
  const kickoffIssue = issues.join(" ");
  function selectSlot(index: number) {
    setActiveSlot(index);
    setPendingSlot(index);
    setCandidate(null);
    setPlacementMessage(
      `Choose an available player for ${slots[index]?.role}.`,
    );
  }
  function choosePlacementPlayer(player: Player) {
    if (player.availability !== "Available") {
      setCandidate(player);
      setPlacementPlayer(null);
      return;
    }
    setCandidate(null);
    if (pendingSlot !== null) {
      placeInPosition(player, pendingSlot);
      return;
    }
    if (placementPlayer?.selection_key === player.selection_key) {
      setPlacementPlayer(null);
      setPlacementMessage(
        "Player selection cleared. Choose another player to place.",
      );
      return;
    }
    setPlacementPlayer(player);
    setPlacementMessage(
      `${player.name} selected. Choose a position or substitute slot.`,
    );
  }
  function placeInPosition(player: Player, slotIndex: number) {
    const issue = starterPlacementIssue(player, slots[slotIndex]?.role ?? "");
    if (issue) {
      setPlacementMessage(issue);
      return;
    }
    setPendingSlot(null);
    assign(player, slotIndex);
    setActiveSlot(slotIndex);
    setPlacementPlayer(null);
    setPlacementMessage(
      `${player.name} assigned to ${slots[slotIndex]?.role ?? "the selected position"}.`,
    );
  }
  function placeOnBench(player: Player, slotIndex: number) {
    setPendingSlot(null);
    assignSubstitute(player, slotIndex);
    setPlacementPlayer(null);
    setPlacementMessage(
      `${player.name} assigned to substitute slot ${slotIndex + 1}.`,
    );
  }
  function beginPlayerDrag(
    event: ReactPointerEvent<HTMLElement>,
    player: Player,
  ) {
    if (player.availability !== "Available") return;
    event.stopPropagation();
    event.currentTarget.setPointerCapture(event.pointerId);
    const next = {
      player,
      pointerId: event.pointerId,
      startX: event.clientX,
      startY: event.clientY,
      x: event.clientX,
      y: event.clientY,
      dragging: false,
    };
    dragStateRef.current = next;
    setDragState(next);
    setPendingSlot(null);
    setPlacementPlayer(player);
    setCandidate(null);
    setPlacementMessage(
      `${player.name} selected. Drag onto a shirt or substitute slot.`,
    );
  }
  function movePlayerDrag(event: ReactPointerEvent<HTMLElement>) {
    const current = dragStateRef.current;
    if (!current || current.pointerId !== event.pointerId) return;
    const dragging =
      current.dragging ||
      Math.hypot(
        event.clientX - current.startX,
        event.clientY - current.startY,
      ) >= 8;
    if (dragging) event.preventDefault();
    const next = {
      ...current,
      x: event.clientX,
      y: event.clientY,
      dragging,
    };
    dragStateRef.current = next;
    setDragState(next);
  }
  function finishPlayerDrag(event: ReactPointerEvent<HTMLElement>) {
    const current = dragStateRef.current;
    if (!current || current.pointerId !== event.pointerId) return;
    if (event.currentTarget.hasPointerCapture(event.pointerId)) {
      event.currentTarget.releasePointerCapture(event.pointerId);
    }
    if (current.dragging) {
      const target = document
        .elementFromPoint(event.clientX, event.clientY)
        ?.closest<HTMLElement>("[data-team-drop]");
      if (target?.dataset.teamDrop === "position") {
        placeInPosition(current.player, Number(target.dataset.slotIndex));
      } else if (target?.dataset.teamDrop === "bench") {
        placeOnBench(current.player, Number(target.dataset.slotIndex));
      } else {
        setPlacementMessage(
          `${current.player.name} was not moved. Drop onto a shirt or substitute slot.`,
        );
      }
    }
    dragStateRef.current = null;
    setDragState(null);
  }
  function cancelPlayerDrag(event: ReactPointerEvent<HTMLElement>) {
    if (event.currentTarget.hasPointerCapture(event.pointerId)) {
      event.currentTarget.releasePointerCapture(event.pointerId);
    }
    dragStateRef.current = null;
    setDragState(null);
  }
  function dragHandle(player: Player) {
    return (
      <span
        aria-hidden="true"
        className="team-drag-handle"
        onClick={(event) => event.stopPropagation()}
        onPointerCancel={cancelPlayerDrag}
        onPointerDown={(event) => beginPlayerDrag(event, player)}
        onPointerMove={movePlayerDrag}
        onPointerUp={finishPlayerDrag}
      >
        ↕
      </span>
    );
  }
  const placementActive = placementPlayer !== null || dragState?.dragging;
  return (
    <>
      <WindowTitle number="03" title="Team selection & tactics" />
      <section className="selection-guide" aria-label="Selection guide">
        <div>
          <strong>
            {placementPlayer
              ? `Place ${placementPlayer.name}`
              : pendingSlot !== null
                ? `Choose a player for ${slots[pendingSlot]?.role}`
                : "Choose player → position, or position → player"}
          </strong>
          <p role="status">{placementMessage}</p>
        </div>
        {(placementPlayer || pendingSlot !== null) && (
          <button
            onClick={() => {
              setPlacementPlayer(null);
              setPendingSlot(null);
              setPlacementMessage(
                "Selection cleared. Choose a player or a shirt to begin.",
              );
            }}
          >
            CANCEL SELECTION
          </button>
        )}
      </section>
      <div className="team-toolbar">
        <label>
          FORMATION
          <select
            value={formation}
            onChange={(event) => {
              setFormation(event.target.value);
              setPendingSlot(null);
              setPlacementPlayer(null);
            }}
          >
            <option value="4-4-2-standard">4-4-2 Standard</option>
            <option value="4-4-2-diamond">4-4-2 Diamond</option>
            <option value="4-4-2-wingers">4-4-2 Wingers</option>
            <option value="4-4-2-cf">4-4-2 Centre Forwards</option>
            <option value="4-4-2-dm">4-4-2 Holding Midfielder</option>
            <option value="4-4-2-am">4-4-2 Attacking Midfielder</option>
            <option value="4-2-3-1">4-2-3-1</option>
            <option value="4-2-3-1-cf">4-2-3-1 Centre Forward</option>
            <option value="4-3-2-1">4-3-2-1</option>
            <option value="4-3-2-1-cf">4-3-2-1 Centre Forward</option>
            <option value="4-3-3">4-3-3</option>
            <option value="3-4-3-standard">3-4-3 Standard</option>
            <option value="3-4-3-diamond">3-4-3 Diamond</option>
            <option value="3-5-2">3-5-2</option>
            <option value="3-5-2-cf">3-5-2 Centre Forwards</option>
            <option value="4-5-1">4-5-1</option>
            <option value="5-3-2">5-3-2</option>
            <option value="5-4-1">5-4-1</option>
          </select>
        </label>
        <label>
          RESULT TYPE
          <select
            value={playback}
            onChange={(event) =>
              setPlayback(savedPlaybackMode(event.target.value))
            }
          >
            <option value="full">Full text</option>
            <option value="instant">Instant result</option>
          </select>
        </label>
      </div>
      <section className="retro-tactics" aria-label="Team tactics">
        <header>TEAM TACTICS</header>
        <div>
          {tacticOptions.map((tactic) => (
            <label key={tactic.key}>
              <span>{tactic.label}</span>
              <select
                value={tactics[tactic.key]}
                onChange={(event) =>
                  setTactics({ ...tactics, [tactic.key]: event.target.value })
                }
              >
                {tactic.options.map(([value, label]) => (
                  <option key={value} value={value}>
                    {label}
                  </option>
                ))}
              </select>
            </label>
          ))}
        </div>
      </section>
      <aside
        className={`selection-confidence selection-confidence-${confidenceAdvice.tone}`}
        aria-label="Assistant team confidence assessment"
      >
        <small>ASSISTANT · TEAM CONFIDENCE</small>
        <strong>{confidenceAdvice.headline}</strong>
        <span>{confidenceAdvice.detail}</span>
      </aside>
      <div className="selection-layout">
        <div className="selection-pitch-column">
          <div className="team-selection-actions" aria-label="Team actions">
            <button
              onClick={() => {
                autoSelect();
                setPendingSlot(null);
                setCandidate(null);
                setPlacementPlayer(null);
                setPlacementMessage(
                  "Your assistant chose by role suitability, then fitness, then skill. Review the explanation below.",
                );
              }}
            >
              ASSISTANT TEAM ADVICE
            </button>
            <button onClick={saveDraft}>SAVE DRAFT</button>
            <button
              disabled={!valid || playDisabled}
              title={kickoffIssue ?? undefined}
              onClick={play}
            >
              PLAY MATCH
            </button>
          </div>
          {kickoffIssue && (
            <p className="finance-warning" role="alert">
              KICK-OFF BLOCKED · {kickoffIssue}
            </p>
          )}
          {valid && placementMessage.startsWith("Your assistant chose") && (
            <details className="auto-selection-explanation">
              <summary>WHY THE ASSISTANT CHOSE THIS XI</summary>
              <ul>
                {autoSelectionReasons(players, starting, formation).map(
                  (reason) => (
                    <li key={reason}>{reason}</li>
                  ),
                )}
              </ul>
            </details>
          )}
          <div
            className="pitch-board"
            aria-label={`${formation} formation board`}
          >
            {slots.map((slot, index) => {
              const player = formationPlayers[index];
              const suitability = player
                ? positionSuitability(
                    player.position,
                    slot.role,
                    formation,
                    player.selection_key,
                    player.skill,
                  )
                : null;
              const fitLabel = suitability
                ? positionSuitabilityLabel(suitability)
                : null;
              const isYouth = player ? player.age < 18 : false;
              const placementSuitability = placementPlayer
                ? positionSuitability(
                    placementPlayer.position,
                    slot.role,
                    formation,
                    placementPlayer.selection_key,
                    placementPlayer.skill,
                  )
                : null;
              const style = {
                "--slot-x": `${slot.x}%`,
                "--slot-y": `${slot.y}%`,
              } as CSSProperties;
              return player ? (
                <button
                  aria-label={`${slot.role}: ${player.name}, ${isYouth ? "Youth" : `${player.skill}, ${fitLabel}`}${placementPlayer && placementSuitability ? ` · ${positionSuitabilityLabel(placementSuitability)} fit for ${placementPlayer.name}` : ""}`}
                  aria-pressed={activeSlot === index}
                  className={`pitch-player ${isYouth ? "pitch-player-youth" : `suitability-${suitability?.toLowerCase()}`} fitness-risk-${fitnessRisk(player.condition)} ${placementActive ? `team-drop-ready team-drop-${placementSuitability?.toLowerCase()}` : ""}`}
                  data-team-drop="position"
                  data-slot-index={index}
                  key={player.selection_key}
                  style={style}
                  onClick={() =>
                    placementPlayer
                      ? placeInPosition(placementPlayer, index)
                      : selectSlot(index)
                  }
                >
                  {dragHandle(player)}
                  <span>{slot.shortRole}</span>
                  {placementSuitability && (
                    <small className="placement-fit">
                      {positionSuitabilityLabel(placementSuitability)} fit
                    </small>
                  )}
                  <b className="pitch-player-name">
                    {player.name.split(" ").at(-1)}
                  </b>
                  <small className="pitch-player-ability">
                    {isYouth ? "Youth" : player.skill}
                  </small>
                  <FitnessIndicator value={player.condition} />
                  <ConfidenceIndicator value={player.confidence} compact />
                </button>
              ) : (
                <button
                  aria-label={`Empty ${slot.role} position`}
                  aria-pressed={activeSlot === index}
                  className={`empty-shirt ${placementActive ? `team-drop-ready team-drop-${placementSuitability?.toLowerCase()}` : ""}`}
                  data-team-drop="position"
                  data-slot-index={index}
                  key={`${formation}-${index}`}
                  style={style}
                  onClick={() =>
                    placementPlayer
                      ? placeInPosition(placementPlayer, index)
                      : selectSlot(index)
                  }
                >
                  {slot.shortRole} · EMPTY
                  {placementSuitability && (
                    <small>
                      {positionSuitabilityLabel(placementSuitability)} fit
                    </small>
                  )}
                </button>
              );
            })}
          </div>
          <section
            className="substitute-selection team-bench-tray"
            aria-label="Five substitute slots"
          >
            <header>
              <strong>SUBSTITUTES</strong>
              <span>
                {substitutePlayers.length}/5 SELECTED · DROP OR TAP TO ASSIGN
              </span>
            </header>
            <div>
              {Array.from({ length: 5 }, (_, index) => {
                const substitute = substitutePlayers[index];
                return substitute ? (
                  <button
                    className={placementActive ? "team-drop-ready" : ""}
                    data-team-drop="bench"
                    data-slot-index={index}
                    key={`sub-${index}`}
                    onClick={() =>
                      placementPlayer
                        ? placeOnBench(placementPlayer, index)
                        : toggleSubstitute(substitute)
                    }
                    title={
                      placementPlayer
                        ? `Assign ${placementPlayer.name} to substitute slot ${index + 1}`
                        : `Remove ${substitute.name} from the bench`
                    }
                  >
                    {dragHandle(substitute)}
                    <b>S{index + 1}</b>
                    <span>{substitute.name}</span>
                    <small>{substitute.position}</small>
                    <FitnessIndicator value={substitute.condition} />
                  </button>
                ) : (
                  <button
                    className={`empty-substitute ${placementActive ? "team-drop-ready" : ""}`}
                    data-team-drop="bench"
                    data-slot-index={index}
                    key={`sub-${index}`}
                    onClick={() =>
                      placementPlayer && placeOnBench(placementPlayer, index)
                    }
                  >
                    <b>S{index + 1}</b>{" "}
                    {placementPlayer ? "TAP TO ASSIGN" : "EMPTY"}
                  </button>
                );
              })}
            </div>
          </section>
        </div>
        <aside className="team-picker">
          <div className="picker-roster">
            <p>
              OPPONENT <strong>{clubName(opponent)}</strong>
            </p>
            <p className={valid ? "valid" : "invalid"}>
              {valid
                ? "✓ VALID XI"
                : `⚠ ${selected.length}/11 selected · REPAIR TEAM OR BENCH`}
            </p>
            {valid && unsuitablePlayers > 0 && (
              <p className="selection-advice">
                ASSISTANT · {unsuitablePlayers} player
                {unsuitablePlayers === 1 ? " is" : "s are"} entirely out of
                position.
              </p>
            )}
            {valid && bench.length === 0 && (
              <p className="selection-advice">
                ASSISTANT · No substitutes selected. The XI is valid, but no
                changes will be available.
              </p>
            )}
            <p className="assignment-prompt">
              {placementPlayer ? (
                <>
                  PLACING <strong>{placementPlayer.name}</strong> · choose a
                  highlighted destination
                </>
              ) : (
                <>
                  SELECT A PLAYER TO PLACE · current position{" "}
                  <strong>{slots[activeSlot]?.role}</strong>
                </>
              )}
            </p>
            <div className="picker-list" aria-label="Squad candidates">
              {orderedPlayers.map((player) => {
                const suitability = positionSuitability(
                  player.position,
                  slots[activeSlot]?.role ?? "Goalkeeper",
                  formation,
                  player.selection_key,
                  player.skill,
                );
                return (
                  <div className="picker-player-row" key={player.selection_key}>
                    <button
                      className={`picker-player suitability-${suitability.toLowerCase()} fitness-risk-${fitnessRisk(player.condition)} ${placementPlayer?.selection_key === player.selection_key ? "placement-player-active" : ""}`}
                      aria-pressed={
                        placementPlayer?.selection_key === player.selection_key
                      }
                      disabled={player.availability !== "Available"}
                      onClick={() => choosePlacementPlayer(player)}
                    >
                      {dragHandle(player)}
                      <span className="picker-player-name">
                        {starting.includes(player.selection_key)
                          ? "XI"
                          : bench.includes(player.selection_key)
                            ? "SUB"
                            : "+"}{" "}
                        {player.name}
                        <small>
                          {player.position} · Age {player.age} ·{" "}
                          {displayedPlayerValuation(
                            player.age,
                            money(player.valuation_minor_units),
                          )}
                        </small>
                      </span>
                      {player.age < 18 ? (
                        <span className="youth-rating-hidden">SKILLS ONLY</span>
                      ) : (
                        <SkillWord value={player.skill} />
                      )}
                      <FitnessIndicator value={player.condition} />
                      <ConfidenceIndicator value={player.confidence} />
                      <strong
                        aria-label={`${slots[activeSlot]?.shortRole} suitability: ${suitability}`}
                      >
                        {slots[activeSlot]?.shortRole}: {suitability}
                      </strong>
                    </button>
                    <button
                      aria-label={`View ${player.name} details`}
                      className="picker-player-details"
                      onClick={() => {
                        setCandidate(player);
                        setPlacementPlayer(null);
                      }}
                    >
                      DETAILS
                    </button>
                  </div>
                );
              })}
            </div>
          </div>
        </aside>
      </div>
      {dragState?.dragging && (
        <div
          className="team-drag-preview"
          style={{ left: dragState.x, top: dragState.y }}
        >
          {dragState.player.name}
        </div>
      )}
      {candidate && (
        <div
          className="player-modal-backdrop"
          role="presentation"
          onMouseDown={(event) => {
            if (event.target === event.currentTarget) setCandidate(null);
          }}
        >
          <section
            aria-labelledby="candidate-dialog-title"
            aria-modal="true"
            className="candidate-dossier candidate-modal"
            role="dialog"
          >
            <div className="candidate-modal-actions">
              <button
                className="secondary-action"
                disabled={
                  candidate.availability !== "Available" ||
                  (bench.length >= 5 &&
                    !bench.includes(candidate.selection_key))
                }
                onClick={() => {
                  toggleSubstitute(candidate);
                  setCandidate(null);
                }}
              >
                {bench.includes(candidate.selection_key)
                  ? "REMOVE FROM BENCH"
                  : starting.includes(candidate.selection_key)
                    ? "MOVE TO BENCH"
                    : "ADD TO BENCH"}
              </button>
              <button
                aria-label={`Add ${candidate.name} to ${slots[activeSlot]?.shortRole ?? "selected position"}`}
                disabled={
                  Boolean(
                    starterPlacementIssue(
                      candidate,
                      slots[activeSlot]?.role ?? "",
                    ),
                  ) || starting[activeSlot] === candidate.selection_key
                }
                onClick={() => {
                  placeInPosition(candidate, activeSlot);
                  setCandidate(null);
                }}
              >
                {starting[activeSlot] === candidate.selection_key
                  ? "ALREADY IN POSITION"
                  : "ADD TO POSITION"}
              </button>
              <button
                autoFocus
                onClick={() => setCandidate(null)}
                aria-label={`Close ${candidate.name} player details`}
              >
                CLOSE
              </button>
            </div>
            <small>SELECTION DOSSIER</small>
            <h3 id="candidate-dialog-title">{candidate.name}</h3>
            <p>
              {candidate.position} · Age {candidate.age} · {candidate.country} ·{" "}
              {candidate.condition} ·{" "}
              {displayedPlayerValuation(
                candidate.age,
                money(candidate.valuation_minor_units),
              )}
            </p>
            <div className="candidate-ratings">
              {candidate.age < 18 ? (
                <span className="youth-rating-hidden">
                  OVERALL HIDDEN · USE SKILL BARS
                </span>
              ) : (
                <span>
                  OVERALL <SkillWord value={candidate.skill} />
                </span>
              )}
              <span>
                {slots[activeSlot]?.shortRole} SUITABILITY
                <strong
                  className={`suitability-${positionSuitability(candidate.position, slots[activeSlot]?.role ?? "Goalkeeper", formation, candidate.selection_key, candidate.skill).toLowerCase()}`}
                >
                  {positionSuitability(
                    candidate.position,
                    slots[activeSlot]?.role ?? "Goalkeeper",
                    formation,
                    candidate.selection_key,
                    candidate.skill,
                  )}
                </strong>
              </span>
              <span>
                FITNESS <FitnessIndicator value={candidate.condition} />
              </span>
              <span>
                CONFIDENCE <strong>{candidate.confidence}</strong>
              </span>
            </div>
            <SeasonSummary
              position={candidate.position}
              statistics={candidate.statistics}
            />
            {assistantFitnessAdvice(
              candidate.condition,
              candidate.availability,
            ) && (
              <p className="assistant-fitness-advice">
                {assistantFitnessAdvice(
                  candidate.condition,
                  candidate.availability,
                )}
              </p>
            )}
            <SkillBreakdown skills={candidate.skills} />
            <fieldset className="individual-tactics">
              <legend>INDIVIDUAL TACTICS</legend>
              <p>Each instruction inherits the team setting until changed.</p>
              {tacticOptions.map((tactic) => (
                <label key={tactic.key}>
                  <span>{tactic.label}</span>
                  <select
                    value={
                      individualTactics[candidate.selection_key]?.[
                        tactic.key
                      ] ?? ""
                    }
                    onChange={(event) => {
                      const current =
                        individualTactics[candidate.selection_key] ?? {};
                      const next = { ...current };
                      if (event.target.value === "") delete next[tactic.key];
                      else next[tactic.key] = event.target.value;
                      setIndividualTactics({
                        ...individualTactics,
                        [candidate.selection_key]: next,
                      });
                    }}
                  >
                    <option value="">
                      Team · {tacticLabel(tactic.key, tactics[tactic.key])}
                    </option>
                    {tactic.options.map(([value, label]) => (
                      <option key={value} value={value}>
                        {label}
                      </option>
                    ))}
                  </select>
                </label>
              ))}
            </fieldset>
            {candidate.availability !== "Available" && (
              <p className="warning">{candidate.availability.toUpperCase()}</p>
            )}
          </section>
        </div>
      )}
    </>
  );
}

function Competitions({
  divisions,
  cups,
  club,
}: {
  divisions: Football["divisions"];
  cups: Football["calendar"]["cups"];
  club: string;
}) {
  const [division, setDivision] = useState(() =>
    defaultDivisionIndex(divisions, club),
  );
  const clubRow = divisions
    .find((item) => item.name === divisions[division].name)
    ?.table.find((item) => item.club_name === club);
  return (
    <>
      <WindowTitle number="04" title="Competitions" />
      <div className="filter-bar">
        {divisions.map((item, index) => (
          <button
            key={item.name}
            aria-pressed={division === index}
            onClick={() => setDivision(index)}
          >
            {item.name}
          </button>
        ))}
      </div>
      <div
        className={`semantic-table league-table${divisions[division].name === "Euro Super League" ? " league-table-super-league" : ""}`}
      >
        <table>
          <caption>{divisions[division].name} table</caption>
          <thead>
            <tr>
              <th>Pos</th>
              <th>Club</th>
              <th>P</th>
              <th>W</th>
              <th>D</th>
              <th>L</th>
              <th>GF</th>
              <th>GA</th>
              <th>GD</th>
              <th>Pts</th>
            </tr>
          </thead>
          <tbody>
            {divisions[division].table.map((row, index) => (
              <tr
                key={row.club_name}
                className={row.club_name === club ? "my-club" : undefined}
              >
                <td>{index + 1}</td>
                <th>
                  <ColouredClubName
                    name={row.club_name}
                    division={divisions[division].name}
                  />
                </th>
                <td>{row.played}</td>
                <td>{row.won}</td>
                <td>{row.drawn}</td>
                <td>{row.lost}</td>
                <td>{row.goals_for}</td>
                <td>{row.goals_against}</td>
                <td>{row.goals_for - row.goals_against}</td>
                <td>{row.points}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      <div className="cup-grid">
        {cups.map((cup) => (
          <article key={cup.name}>
            <small>CUP COMPETITION</small>
            <h3>{cup.name}</h3>
            <p>Holder: {cup.winner ? clubName(cup.winner) : "To be decided"}</p>
            {cup.rounds.map((round) => (
              <p key={round.round}>
                {round.label ?? `Round ${round.round}`} · {round.date}:{" "}
                {round.ties} ties
              </p>
            ))}
          </article>
        ))}
        <article>
          <small>CLUB SEASON</small>
          <h3>{clubName(club)}</h3>
          <p>
            {clubRow?.played ?? 0} played · {clubRow?.won ?? 0} won
          </p>
          <p>
            Honours:{" "}
            {cups.some((cup) => cup.winner === club)
              ? cups
                  .filter((cup) => cup.winner === club)
                  .map((cup) => cup.name)
                  .join(", ")
              : "None this season"}
          </p>
        </article>
      </div>
    </>
  );
}

function Statistics({
  divisions,
  fixtures,
  clubDivision,
  managedClub,
}: {
  divisions: Football["divisions"];
  fixtures: Fixture[];
  clubDivision: string;
  managedClub: string;
}) {
  const [selectedDivision, setSelectedDivision] = useState(clubDivision);
  const division =
    divisions.find((item) => item.name === selectedDivision) ?? divisions[0];

  if (!division) {
    return (
      <>
        <WindowTitle number="06" title="Division statistics" />
        <p>No division records are available.</p>
      </>
    );
  }

  const statistics = calculateDivisionStatistics(
    division.name,
    division.table,
    fixtures,
  );
  const records: { label: string; unit: string; record: DivisionRecord }[] = [
    { label: "Most wins", unit: "wins", record: statistics.mostWins },
    { label: "Most losses", unit: "losses", record: statistics.mostLosses },
    {
      label: "Longest winning run",
      unit: "games",
      record: statistics.longestWinningRun,
    },
    {
      label: "Games lost in a row",
      unit: "games",
      record: statistics.longestLosingRun,
    },
    {
      label: "Longest run without a win",
      unit: "games",
      record: statistics.longestWinlessRun,
    },
    {
      label: "Best attack",
      unit: "goals",
      record: statistics.mostGoalsScored,
    },
    {
      label: "Best defence",
      unit: "goals conceded",
      record: statistics.bestDefence,
    },
    {
      label: "Most goals conceded",
      unit: "goals",
      record: statistics.mostGoalsConceded,
    },
    { label: "Most draws", unit: "draws", record: statistics.mostDraws },
  ];

  return (
    <>
      <WindowTitle number="06" title="Division statistics" />
      <div className="filter-bar statistics-tabs" aria-label="Division">
        {divisions.map((item) => (
          <button
            key={item.name}
            aria-pressed={division.name === item.name}
            onClick={() => setSelectedDivision(item.name)}
          >
            {item.name}
          </button>
        ))}
      </div>
      <p className="statistics-intro">
        Season records through the latest completed league fixtures.
      </p>
      <div className="statistics-grid">
        {records.map(({ label, unit, record }) => (
          <article key={label}>
            <small>{label}</small>
            <strong>{record.value}</strong>
            <h3>
              {record.clubs.length > 0
                ? record.clubs.map((name, index) => (
                    <span key={name}>
                      {index > 0 && (
                        <span className="statistics-club-separator"> · </span>
                      )}
                      <span
                        className={`statistics-club-name${name === managedClub ? " statistics-club-name-managed" : ""}`}
                      >
                        <ColouredClubName
                          name={name}
                          division={division.name}
                        />
                      </span>
                    </span>
                  ))
                : "Awaiting results"}
            </h3>
            <p>{record.value === 1 ? unit.replace(/s$/, "") : unit}</p>
          </article>
        ))}
      </div>
      <div className="semantic-table club-records-table">
        <table>
          <caption>{division.name} all-time club records</caption>
          <thead>
            <tr>
              <th>Club</th>
              <th>League</th>
              <th>FA Cup</th>
              <th>League Cup</th>
              <th>Win run</th>
              <th>Unbeaten</th>
              <th>Winless</th>
              <th>Loss run</th>
              <th>GF high</th>
              <th>GA high</th>
            </tr>
          </thead>
          <tbody>
            {division.table.map((row) => (
              <tr
                className={
                  row.club_name === managedClub ? "my-club" : undefined
                }
                key={row.club_name}
              >
                <th>
                  <ColouredClubName
                    name={row.club_name}
                    division={division.name}
                  />
                </th>
                <td>{row.records.league_wins}</td>
                <td>{row.records.fa_cup_wins}</td>
                <td>{row.records.league_cup_wins}</td>
                <td>{row.records.longest_winning_run}</td>
                <td>{row.records.longest_unbeaten_run}</td>
                <td>{row.records.longest_winless_run}</td>
                <td>{row.records.longest_losing_run}</td>
                <td>{row.records.most_goals_scored}</td>
                <td>{row.records.most_goals_conceded}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </>
  );
}

function CupFixturesAndResults({
  competitions,
  managedClub,
  clubDivisions,
}: {
  competitions: CompetitionDetail[];
  managedClub: string;
  clubDivisions: ClubDivisionLookup;
}) {
  const [section, setSection] = useState<"League Cup" | "FA Cup" | "Europe">(
    "League Cup",
  );
  const european = competitions.filter((competition) =>
    isEuropeanCompetition(competition.name),
  );
  const [europeanCompetition, setEuropeanCompetition] =
    useState("European Cup");
  const selected =
    section === "Europe"
      ? (european.find(
          (competition) => competition.name === europeanCompetition,
        ) ?? european[0])
      : competitions.find((competition) => competition.name === section);

  return (
    <>
      <WindowTitle number="CUP" title="Cup fixtures & results" />
      <div className="filter-bar competition-result-tabs" aria-label="Cup">
        {(["League Cup", "FA Cup", "Europe"] as const).map((item) => (
          <button
            key={item}
            aria-pressed={section === item}
            onClick={() => setSection(item)}
          >
            {item}
          </button>
        ))}
      </div>
      {section === "Europe" && (
        <div
          className="filter-bar competition-result-tabs competition-result-subtabs"
          aria-label="European competition"
        >
          {european.map((competition) => (
            <button
              key={competition.name}
              aria-pressed={competition.name === selected?.name}
              onClick={() => setEuropeanCompetition(competition.name)}
            >
              {competition.name}
            </button>
          ))}
        </div>
      )}
      {selected ? (
        <CompetitionResults
          competition={selected}
          managedClub={managedClub}
          clubDivisions={clubDivisions}
        />
      ) : (
        <p className="empty-state">COMPETITION DETAILS UNAVAILABLE</p>
      )}
    </>
  );
}

function CompetitionResults({
  competition,
  managedClub,
  clubDivisions,
  date,
  compact = false,
}: {
  competition: CompetitionDetail;
  managedClub: string;
  clubDivisions: ClubDivisionLookup;
  date?: string;
  compact?: boolean;
}) {
  const fixtures = date
    ? competition.fixtures.filter((fixture) => fixture.date === date)
    : competition.fixtures;
  const slots = compact
    ? []
    : competition.slots.filter(
        (slot) =>
          !competition.fixtures.some(
            (fixture) =>
              fixture.round === slot.round &&
              fixture.date === slot.date &&
              (slot.leg == null || fixture.leg === slot.leg),
          ),
      );
  const roundSections = buildCompetitionRoundSections(fixtures, slots);

  return (
    <div className="competition-results">
      <header>
        <div>
          <small>FIXTURES & RESULTS</small>
          <h2>{competition.name}</h2>
        </div>
        <strong>
          {competition.winner
            ? `WINNERS · ${competition.winner}`
            : competition.stage
              ? competition.stage.replaceAll("-", " ").toUpperCase()
              : "IN PROGRESS"}
        </strong>
      </header>
      <div className="competition-retro-board">
        <div className="competition-round-grid">
          {roundSections.map((section) => {
            const ties = buildCompetitionTies(section.fixtures);
            const dates = [
              ...new Set([
                ...section.fixtures.map((fixture) => fixture.date),
                ...section.slots.map((slot) => slot.date),
              ]),
            ];
            const isLargeRound = ties.length > 12;

            return (
              <section
                className={`competition-round-panel${isLargeRound ? " competition-round-large" : ""}`}
                key={section.key}
              >
                <header>
                  <div>
                    <small>ROUND RECORD</small>
                    <h3>
                      {section.groupMatchday
                        ? `GROUP STAGE · MATCHDAY ${section.groupMatchday}`
                        : matchStageLabel(competition.name, section.round)}
                    </h3>
                  </div>
                  <time>{dates.join(" · ")}</time>
                </header>
                <div className="competition-tie-list">
                  {ties.map((tie) => (
                    <CompetitionTieResult
                      key={tie.key}
                      tie={tie}
                      managedClub={managedClub}
                      clubDivisions={clubDivisions}
                    />
                  ))}
                  {section.slots.length > 0 && (
                    <article className="competition-tie competition-tie-pending">
                      <div className="competition-tie-scoreline">
                        <span>TBC</span>
                        <strong>v</strong>
                        <span>TBC</span>
                      </div>
                      <div className="competition-leg-records">
                        {section.slots.map((slot, index) => (
                          <small key={`${slot.date}-${slot.leg ?? 0}`}>
                            <span>
                              {slot.leg
                                ? `${ordinal(slot.leg).toUpperCase()} LEG`
                                : slot.stage === "group-phase"
                                  ? `MATCHDAY ${index + 1}`
                                  : "DRAW PENDING"}
                            </span>
                            <time>{slot.date}</time>
                          </small>
                        ))}
                      </div>
                    </article>
                  )}
                </div>
              </section>
            );
          })}
        </div>
        {roundSections.length === 0 && competition.groups.length === 0 && (
          <p className="empty-state">NO FIXTURES HAVE BEEN SET</p>
        )}
        {competition.groups.length > 0 && (
          <div className="european-group-grid">
            {competition.groups.map((group) => (
              <div className="semantic-table" key={group.name}>
                <table>
                  <caption>
                    {competition.name} · Group {group.name}
                  </caption>
                  <thead>
                    <tr>
                      <th>Pos</th>
                      <th>Club</th>
                      <th>P</th>
                      <th>W</th>
                      <th>D</th>
                      <th>L</th>
                      <th>GD</th>
                      <th>Pts</th>
                    </tr>
                  </thead>
                  <tbody>
                    {group.table.map((row, index) => (
                      <tr
                        key={row.club_name}
                        className={
                          row.club_name === managedClub ? "my-club" : undefined
                        }
                      >
                        <td>{index + 1}</td>
                        <th>
                          <ColouredClubName
                            name={row.club_name}
                            division={clubDivisions[row.club_name]}
                          />
                        </th>
                        <td>{row.played}</td>
                        <td>{row.won}</td>
                        <td>{row.drawn}</td>
                        <td>{row.lost}</td>
                        <td>{row.goals_for - row.goals_against}</td>
                        <td>{row.points}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
}

function CompetitionTieResult({
  tie,
  managedClub,
  clubDivisions,
}: {
  tie: CompetitionTie;
  managedClub: string;
  clubDivisions: ClubDivisionLookup;
}) {
  const aggregate = aggregateForTie(tie);
  const isTwoLegTie = tie.fixtures.some((fixture) => fixture.leg != null);
  const fixture = tie.fixtures[0];
  const resolvedBy = tie.fixtures.findLast(
    (item) => item.resolved_by != null,
  )?.resolved_by;
  const isManaged = [tie.homeClub, tie.awayClub].includes(managedClub);
  const score = isTwoLegTie
    ? aggregate
      ? `${aggregate.home}–${aggregate.away}`
      : "v"
    : fixture.home_goals === null || fixture.away_goals === null
      ? "v"
      : `${fixture.home_goals}–${fixture.away_goals}`;

  return (
    <article
      className={`competition-tie${isManaged ? " managed-fixture" : ""}`}
    >
      <div className="competition-tie-scoreline">
        <ColouredClubName
          name={tie.homeClub}
          division={clubDivisions[tie.homeClub]}
        />
        <strong>{score}</strong>
        <ColouredClubName
          name={tie.awayClub}
          division={clubDivisions[tie.awayClub]}
        />
      </div>
      {isTwoLegTie ? (
        <div className="competition-leg-records">
          {tie.fixtures.map((leg) => (
            <small key={leg.fixture_index}>
              <span>{ordinal(leg.leg ?? 1).toUpperCase()} LEG</span>
              <span>
                {leg.home_club}{" "}
                {leg.home_goals === null || leg.away_goals === null
                  ? "v"
                  : `${leg.home_goals}–${leg.away_goals}`}{" "}
                {leg.away_club}
              </span>
            </small>
          ))}
          {aggregate && (
            <small className="competition-aggregate">
              <span>AGGREGATE</span>
              <strong>
                {aggregate.home}–{aggregate.away}
                {resolvedBy === "away-goals"
                  ? " · AWAY GOALS"
                  : resolvedBy === "penalties"
                    ? " · PENALTIES"
                    : ""}
              </strong>
            </small>
          )}
        </div>
      ) : (
        <small className="competition-single-date">
          {fixture.group ? `GROUP ${fixture.group} · ` : ""}
          {fixture.date}
        </small>
      )}
    </article>
  );
}

function Fixtures({
  fixtures,
  clubNameValue,
  season,
  clubDivisions,
}: {
  fixtures: Fixture[];
  clubNameValue: string;
  season: number;
  clubDivisions: ClubDivisionLookup;
}) {
  const clubFixtures = fixturesForClubSchedule(fixtures, clubNameValue);
  const europeanCompetitions = new Set(
    clubFixtures
      .filter((fixture) =>
        ["European Cup", "Cup Winners' Cup", "UEFA Cup"].includes(
          fixture.competition,
        ),
      )
      .map((fixture) => fixture.competition),
  );
  const cupMarkers = [
    ...cupCalendar(season),
    ...europeanCalendar(season).filter((marker) =>
      europeanCompetitions.has(marker.competition),
    ),
  ]
    .filter(
      (cupWeek) =>
        !clubFixtures.some(
          (fixture) =>
            fixture.competition === cupWeek.competition &&
            fixture.round === cupWeek.round &&
            (cupWeek.leg !== null
              ? fixture.leg === cupWeek.leg
              : ["European Cup", "Cup Winners' Cup", "UEFA Cup"].includes(
                    cupWeek.competition,
                  )
                ? fixture.date === cupWeek.date
                : true),
        ),
    )
    .map((cupWeek) => ({
      ...cupWeek,
      status: cupStatus(fixtures, clubFixtures, cupWeek, clubNameValue),
    }));
  const orderedEntries = [
    ...clubFixtures.map((fixture) => ({
      kind: "fixture" as const,
      fixture,
      date: fixture.date,
    })),
    ...cupMarkers.map((marker) => ({
      kind: "marker" as const,
      marker,
      date: marker.date,
    })),
  ].sort(
    (left, right) =>
      left.date.localeCompare(right.date) ||
      (left.kind === "fixture" ? left.fixture.fixture_index : 999999) -
        (right.kind === "fixture" ? right.fixture.fixture_index : 999999),
  );

  return (
    <>
      <WindowTitle number="05" title="Fixtures & results" />
      <div className="fixture-board">
        {orderedEntries.map((entry) =>
          entry.kind === "fixture" ? (
            <article
              className={`fixture-card fixture-${fixtureVenue(entry.fixture.home_club, clubNameValue)} ${fixtureCompetitionClass(entry.fixture.competition)}`}
              key={entry.fixture.fixture_index}
            >
              <time>{entry.fixture.date}</time>
              <small>
                {entry.fixture.competition} ·{" "}
                {isCupFixture(entry.fixture)
                  ? matchStageLabel(
                      entry.fixture.competition,
                      entry.fixture.round,
                    )
                  : `${isCupOrFriendly(entry.fixture) ? "ROUND" : "WEEK"} ${entry.fixture.round}`}
              </small>
              <span className="fixture-venue">
                {fixtureVenue(entry.fixture.home_club, clubNameValue)} GAME
              </span>
              <FixtureResultBadge
                clubNameValue={clubNameValue}
                fixture={entry.fixture}
              />
              <p>
                <ColouredClubName
                  name={entry.fixture.home_club}
                  division={clubDivisions[entry.fixture.home_club]}
                />
                <strong>
                  {entry.fixture.home_goals === null
                    ? "v"
                    : `${entry.fixture.home_goals}–${entry.fixture.away_goals}`}
                </strong>
                <ColouredClubName
                  name={entry.fixture.away_club}
                  division={clubDivisions[entry.fixture.away_club]}
                />
              </p>
            </article>
          ) : (
            <article
              className={`cup-week-marker ${fixtureCompetitionClass(entry.marker.competition)}`}
              key={`${entry.marker.competition}-${entry.marker.stage}-${entry.marker.date}-${entry.marker.leg ?? "single"}`}
            >
              <time>{entry.marker.date}</time>
              <small>
                {entry.marker.competition} ·{" "}
                {matchStageLabel(entry.marker.competition, entry.marker.round)}
                {entry.marker.leg !== null ? ` · LEG ${entry.marker.leg}` : ""}
              </small>
              <p>
                <strong>{entry.marker.status}</strong>
              </p>
            </article>
          ),
        )}
      </div>
    </>
  );
}
function FixtureResultBadge({
  fixture,
  clubNameValue,
}: {
  fixture: Fixture;
  clubNameValue: string;
}) {
  const result = fixtureResult(
    fixture.home_club,
    clubNameValue,
    fixture.home_goals,
    fixture.away_goals,
  );
  if (!result) return null;

  const label = result === "win" ? "Win" : result === "draw" ? "Draw" : "Loss";

  return (
    <span
      aria-label={label}
      className={`fixture-result fixture-result-${result}`}
      title={label}
    >
      {label.charAt(0)}
    </span>
  );
}
type CupWeek = {
  competition: string;
  round: number;
  leg: number | null;
  stage: string;
  date: string;
};
function cupCalendar(season: number): CupWeek[] {
  const competitions: Record<string, { firstRound: number; dates: string[] }> =
    {
      "FA Cup": {
        firstRound: 1,
        dates: ["10-14", "11-04", "12-02", "12-23", "01-13", "02-10", "03-06"],
      },
      "League Cup": {
        firstRound: 2,
        dates: ["08-19", "09-09", "09-30", "10-21", "11-11", "11-25"],
      },
    };
  return Object.entries(competitions).flatMap(
    ([competition, { firstRound, dates }]) =>
      dates.map((monthDay, index) => ({
        competition,
        round: firstRound + index,
        leg: null,
        stage:
          firstRound + index === 7 ? "final" : `round-${firstRound + index}`,
        date: `${Number(monthDay.slice(0, 2)) < 7 ? 2026 + season : 2025 + season}-${monthDay}`,
      })),
  );
}
function europeanCalendar(season: number): CupWeek[] {
  const seasonDate = (monthDay: string) =>
    `${Number(monthDay.slice(0, 2)) < 7 ? 2026 + season : 2025 + season}-${monthDay}`;
  const knockoutDates = [
    ["09-02", "09-09"],
    ["10-07", "10-14"],
    ["11-04", "11-11"],
    ["12-02", "12-09"],
    ["01-13", "01-27"],
  ];
  const reserved: CupWeek[] = [];
  for (const competition of ["European Cup", "Cup Winners' Cup", "UEFA Cup"]) {
    const finalRound =
      competition === "European Cup"
        ? 2
        : competition === "Cup Winners' Cup"
          ? 4
          : 5;
    knockoutDates.slice(0, finalRound).forEach((legs, roundIndex) =>
      legs.forEach((monthDay, legIndex) =>
        reserved.push({
          competition,
          round: roundIndex + 1,
          leg: legIndex + 1,
          stage: `round-${roundIndex + 1}`,
          date: seasonDate(monthDay),
        }),
      ),
    );
  }
  ["11-04", "11-18", "12-02", "12-16", "01-13", "01-27"].forEach((monthDay) =>
    reserved.push({
      competition: "European Cup",
      round: 3,
      leg: null,
      stage: "group-phase",
      date: seasonDate(monthDay),
    }),
  );
  reserved.push(
    {
      competition: "Cup Winners' Cup",
      round: 5,
      leg: null,
      stage: "final",
      date: seasonDate("01-27"),
    },
    {
      competition: "European Cup",
      round: 4,
      leg: null,
      stage: "final",
      date: seasonDate("03-13"),
    },
  );
  return reserved;
}
function cupStatus(
  allFixtures: Fixture[],
  clubFixtures: Fixture[],
  cupWeek: CupWeek,
  clubNameValue: string,
): string {
  if (
    ["European Cup", "Cup Winners' Cup", "UEFA Cup"].includes(
      cupWeek.competition,
    )
  ) {
    return "EUROPEAN FIXTURE WEEK RESERVED";
  }
  const eliminated = clubFixtures.some((fixture) => {
    if (
      fixture.competition !== cupWeek.competition ||
      fixture.home_goals === null ||
      fixture.away_goals === null
    )
      return false;
    return fixture.home_club === clubNameValue
      ? fixture.home_goals < fixture.away_goals
      : fixture.away_goals < fixture.home_goals;
  });
  if (eliminated) return "CLUB ELIMINATED · CUP ROUND CONTINUES";
  const roundScheduled = allFixtures.some(
    (fixture) =>
      fixture.competition === cupWeek.competition &&
      fixture.round === cupWeek.round &&
      (cupWeek.leg !== null
        ? fixture.leg === cupWeek.leg
        : ["European Cup", "Cup Winners' Cup", "UEFA Cup"].includes(
              cupWeek.competition,
            )
          ? fixture.date === cupWeek.date
          : true),
  );
  return roundScheduled
    ? "BYE · NO CLUB FIXTURE"
    : "DRAW PENDING · CUP WEEK RESERVED";
}
function isCupOrFriendly(fixture: Fixture): boolean {
  return [
    "FA Cup",
    "League Cup",
    "European Cup",
    "Cup Winners' Cup",
    "UEFA Cup",
    "Pre-season friendly",
  ].includes(fixture.competition);
}
function isCupFixture(fixture: Fixture): boolean {
  return [
    "FA Cup",
    "League Cup",
    "European Cup",
    "Cup Winners' Cup",
    "UEFA Cup",
  ].includes(fixture.competition);
}
function isEuropeanCompetition(competition: string): boolean {
  return ["European Cup", "Cup Winners' Cup", "UEFA Cup"].includes(competition);
}
export function UserManual() {
  const [activeSection, setActiveSection] = useState(
    manualSections[0]?.id ?? "",
  );
  const [query, setQuery] = useState("");
  const normalizedQuery = query.trim().toLowerCase();
  const visibleSections = normalizedQuery
    ? manualSections
        .map((section) => ({
          ...section,
          topics: section.topics.filter((topic) =>
            [topic.title, ...topic.paragraphs, ...topic.bullets]
              .join(" ")
              .toLowerCase()
              .includes(normalizedQuery),
          ),
        }))
        .filter(
          (section) =>
            section.title.toLowerCase().includes(normalizedQuery) ||
            section.topics.length > 0,
        )
    : manualSections.filter((section) => section.id === activeSection);

  return (
    <>
      <WindowTitle number="11" title="The Gaffer user manual" />
      <div className="manual-tools">
        <label>
          SEARCH THE MANUAL
          <input
            type="search"
            value={query}
            placeholder="Try transfers, confidence or cups"
            onChange={(event) => setQuery(event.target.value)}
          />
        </label>
        {query && <button onClick={() => setQuery("")}>CLEAR SEARCH</button>}
      </div>
      <div className="manual-layout">
        <nav className="manual-contents" aria-label="Manual contents">
          <small>CONTENTS</small>
          {manualSections.map((section, index) => (
            <button
              aria-current={activeSection === section.id ? "page" : undefined}
              key={section.id}
              onClick={() => {
                setQuery("");
                setActiveSection(section.id);
              }}
            >
              <b>{String(index + 1).padStart(2, "0")}</b>
              {section.title}
            </button>
          ))}
        </nav>
        <article className="manual-page" aria-live="polite">
          {visibleSections.length === 0 && (
            <section>
              <h2>No matching guidance</h2>
              <p>Try a broader football or management term.</p>
            </section>
          )}
          {visibleSections.map((section) => (
            <section key={section.id}>
              <header>
                <small>THE GAFFER · OFFICIAL HANDBOOK</small>
                <h1>{section.title}</h1>
              </header>
              {section.topics.map((topic) => (
                <div className="manual-topic" key={topic.title}>
                  {topic.title !== "Overview" && <h2>{topic.title}</h2>}
                  {topic.paragraphs.map((paragraph) => (
                    <p key={paragraph}>{paragraph}</p>
                  ))}
                  {topic.bullets.length > 0 && (
                    <ul>
                      {topic.bullets.map((bullet) => (
                        <li key={bullet}>{bullet}</li>
                      ))}
                    </ul>
                  )}
                </div>
              ))}
            </section>
          ))}
        </article>
      </div>
    </>
  );
}
function Report({
  report,
  playbackKey,
  reducedMotion,
  managedClub,
  substitutes,
  squadPlayers,
  formation,
  tactics,
  replayOnly,
  onFinished,
  onLiveManagementChange,
}: {
  report: MatchReport | null;
  playbackKey: string;
  reducedMotion: boolean;
  managedClub: string;
  substitutes: {
    selection_key: number;
    name: string;
    position: string;
    skill: string;
  }[];
  squadPlayers: {
    selection_key: number;
    name: string;
    position: string;
    skill: string;
  }[];
  formation: string;
  tactics: TeamTactics;
  replayOnly: boolean;
  onFinished: () => void;
  onLiveManagementChange: (
    command: LiveManagementCommand,
  ) => Promise<LiveManagementUpdate>;
}) {
  if (!report)
    return (
      <>
        <WindowTitle number="06" title="Match report" />
        <div className="empty-state">NO MATCH REPORT YET</div>
      </>
    );
  return (
    <>
      <WindowTitle number="06" title="Match report" />
      <MatchViewer
        key={playbackKey}
        report={report}
        playbackKey={playbackKey}
        reducedMotion={reducedMotion}
        managedClub={managedClub}
        substitutes={substitutes}
        squadPlayers={squadPlayers}
        initialFormation={formation}
        initialTactics={tactics}
        replayOnly={replayOnly}
        onFinished={onFinished}
        onLiveManagementChange={onLiveManagementChange}
      />
    </>
  );
}

function money(value: number) {
  const pounds = value / 100;
  const sign = pounds < 0 ? "−" : "";
  const absolute = Math.abs(pounds);
  if (absolute >= 1_000_000)
    return `${sign}£${(absolute / 1_000_000).toFixed(1)}m`;
  if (absolute >= 1_000) return `${sign}£${(absolute / 1_000).toFixed(0)}k`;
  return `${sign}£${absolute.toFixed(0)}`;
}

function strongestReputationArea(reputation: Record<string, string>): string {
  const rank = ["Local", "Regional", "National", "Continental", "World class"];
  return (
    Object.entries(reputation).sort(
      (left, right) => rank.indexOf(right[1]) - rank.indexOf(left[1]),
    )[0]?.[0] ?? "results"
  );
}

function budgetMoney(value: number) {
  const pounds = value / 100;
  const sign = pounds < 0 ? "−" : "";
  const absolute = Math.abs(pounds);
  if (absolute >= 1_000_000)
    return `${sign}£${(absolute / 1_000_000).toFixed(2)}m`;
  if (absolute >= 1_000) return `${sign}£${(absolute / 1_000).toFixed(1)}k`;
  return `${sign}£${absolute.toFixed(0)}`;
}

function budgetFit(
  commitment: number,
  available: number,
): "comfortable" | "close" | "over" {
  if (commitment > available) return "over";
  if (commitment > available * 0.75) return "close";
  return "comfortable";
}

function SpendingPower({ finance }: { finance: Economy["finance"] }) {
  return (
    <section className="spending-power" aria-label="Spending power">
      <h3>SPENDING POWER</h3>
      <dl className="spending-power-values">
        <div className="spending-power-available">
          <dt>Available spending</dt>
          <dd>{budgetMoney(finance.available_transfer_funds_minor_units)}</dd>
        </div>
        <div>
          <dt>Cash balance</dt>
          <dd>{money(finance.cash_minor_units)}</dd>
        </div>
        <div>
          <dt>Transfer budget</dt>
          <dd>{budgetMoney(finance.transfer_budget_minor_units)}</dd>
        </div>
        <div>
          <dt>Reserved bids</dt>
          <dd>{money(finance.reserved_transfer_funds_minor_units)}</dd>
        </div>
      </dl>
      <p>
        {finance.cash_minor_units < finance.transfer_budget_minor_units
          ? "Limited by your cash balance."
          : finance.cash_minor_units > finance.transfer_budget_minor_units
            ? "Limited by your transfer budget."
            : "Cash and the transfer budget set the same limit."}{" "}
        Reserved bids reduce it. Signing and agent fees need cash.
      </p>
    </section>
  );
}

function MarketSpendingPower({
  economy,
  command,
}: {
  economy: Economy;
  command: (
    command: Record<string, unknown>,
    onError?: (message: string) => void,
  ) => Promise<Economy | null>;
}) {
  const reallocation = economy.finance.wage_budget_reallocation;
  return (
    <>
      {economy.finance.budget_review?.warning && (
        <p className="finance-warning">
          CHAIRMAN&apos;S BUDGET REVIEW ·{" "}
          {economy.finance.budget_review.warning}
          {economy.finance.budget_review.wage_overage_minor_units > 0 && (
            <>
              {" "}
              Over by{" "}
              {money(economy.finance.budget_review.wage_overage_minor_units)}
              /week.
            </>
          )}
        </p>
      )}
      <SpendingPower finance={economy.finance} />
      <p>
        AVAILABLE WAGE BUDGET ·{" "}
        {money(economy.finance.available_wage_budget_minor_units)}/week
      </p>
      {reallocation.eligible && (
        <div className="finance-warning">
          <p>
            Cover {money(reallocation.weekly_shortfall_minor_units)}/week for
            the remaining {reallocation.weeks_remaining} weeks by moving{" "}
            {money(reallocation.cost_minor_units)} from the transfer budget.
          </p>
          <button
            type="button"
            disabled={!reallocation.affordable}
            onClick={() =>
              void command({ operation: "reallocate-wage-budget" })
            }
          >
            {reallocation.affordable
              ? "REALLOCATE TRANSFER BUDGET"
              : "INSUFFICIENT TRANSFER BUDGET"}
          </button>
        </div>
      )}
    </>
  );
}

function CompletedSeasonHistory({
  title,
  history,
  openSeasonSquad,
}: {
  title: string;
  history: (ClubSeasonHistory | ManagerSeason)[];
  openSeasonSquad?: (season: ManagerSeason) => void;
}) {
  return (
    <div className="semantic-table living-wide season-history-table">
      <table>
        <caption>{title}</caption>
        <thead>
          <tr>
            <th>Season</th>
            {openSeasonSquad && <th>Club</th>}
            <th>Division</th>
            <th>Pos</th>
            <th>Pts</th>
            <th>FA Cup</th>
            <th>League Cup</th>
            {openSeasonSquad && <th>Squad</th>}
          </tr>
        </thead>
        <tbody>
          {history.length === 0 ? (
            <tr>
              <td colSpan={openSeasonSquad ? 8 : 6}>
                No completed seasons yet.
              </td>
            </tr>
          ) : (
            [...history].reverse().map((entry) => (
              <tr
                key={`${entry.season}-${"club_name" in entry ? entry.club_name : entry.division}`}
              >
                <td>{entry.season}</td>
                {openSeasonSquad && (
                  <th>{"club_name" in entry ? entry.club_name : "—"}</th>
                )}
                <td>{entry.division}</td>
                <td>{entry.position}</td>
                <td>{entry.points ?? "—"}</td>
                <td>{cupSeasonLabel(entry.fa_cup)}</td>
                <td>{cupSeasonLabel(entry.league_cup)}</td>
                {openSeasonSquad && (
                  <td>
                    {"club_name" in entry && entry.squad_snapshot?.length ? (
                      <button onClick={() => openSeasonSquad(entry)}>
                        View season {entry.season} squad
                      </button>
                    ) : (
                      "—"
                    )}
                  </td>
                )}
              </tr>
            ))
          )}
        </tbody>
      </table>
    </div>
  );
}

function SeasonSquadHistory({
  season,
  close,
}: {
  season: ManagerSeason;
  close: () => void;
}) {
  const missingCount = season.squad_statistics_recorded ? 0 : "—";
  return (
    <article className="assistant-squad-report season-squad-history">
      <header>
        <p>CAREER HISTORY · SEASON {season.season}</p>
        <h1>{season.club_name} squad</h1>
        <p>
          {season.division} · {ordinal(season.position)}
        </p>
        <button autoFocus onClick={close}>
          Return to season
        </button>
      </header>
      <div className="semantic-table">
        <table>
          <caption>Squad at the end of season {season.season}</caption>
          <thead>
            <tr>
              <th scope="col">Player</th>
              <th scope="col">Position</th>
              <th scope="col">Age</th>
              <th scope="col">Skill</th>
              <th scope="col">Apps</th>
              <th scope="col">As sub</th>
              <th scope="col">Goals</th>
              <th scope="col">Assists</th>
              <th scope="col">Avg rating</th>
            </tr>
          </thead>
          <tbody>
            {(season.squad_snapshot ?? []).map((player, index) => (
              <tr key={`${player.name}-${index}`}>
                <th scope="row">{player.name}</th>
                <td>{player.position}</td>
                <td>{player.age}</td>
                <td>{player.age >= 18 ? player.skill : "—"}</td>
                <td>{player.stats?.[0] ?? missingCount}</td>
                <td>{player.stats?.[1] ?? missingCount}</td>
                <td>{player.stats?.[2] ?? missingCount}</td>
                <td>{player.stats?.[3] ?? missingCount}</td>
                <td>
                  {player.stats?.[4] == null
                    ? "—"
                    : (player.stats[4] / 10).toFixed(1)}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      {!season.squad_statistics_recorded && (
        <p>Player match statistics were not captured for this season.</p>
      )}
      {!!season.board_objectives?.length && (
        <section>
          <h2>Board objectives</h2>
          <ul>
            {season.board_objectives.map((objective) => (
              <li key={objective.label}>
                {objective.label} · {objective.status}
              </li>
            ))}
          </ul>
        </section>
      )}
    </article>
  );
}

function ClubBrowser({
  divisions,
  managedClub,
  managedDivision,
  economy,
  command,
  targetClub,
  living,
  respondToApproach,
}: {
  divisions: Football["divisions"];
  managedClub: string;
  managedDivision: string;
  economy: Economy;
  command: (
    command: Record<string, unknown>,
    onError?: (message: string) => void,
  ) => Promise<Economy | null>;
  targetClub: string | null;
  living: LivingCareer | null;
  respondToApproach: (command: Record<string, unknown>) => Promise<void>;
}) {
  const browserDivisions: {
    name: string;
    clubs: {
      club_name: string;
      row?: Football["divisions"][number]["table"][number];
    }[];
  }[] = [
    ...divisions.map((division) => ({
      name: division.name,
      clubs: division.table.map((row) => ({
        club_name: row.club_name,
        row,
      })),
    })),
    {
      name: "Non League Europe",
      clubs: economy.club_directory
        .filter((club) => club.division === "European non-league")
        .map((club) => ({ club_name: club.name })),
    },
    {
      name: "Non League England",
      clubs: economy.club_directory
        .filter((club) => club.division === "English non-league")
        .map((club) => ({ club_name: club.name })),
    },
  ];
  const targetDivision = targetClub
    ? browserDivisions.findIndex((division) =>
        division.clubs.some((club) => club.club_name === targetClub),
      )
    : -1;
  const initialDivision = Math.max(
    0,
    targetDivision >= 0
      ? targetDivision
      : browserDivisions.findIndex(
          (division) => division.name === managedDivision,
        ),
  );
  const [divisionIndex, setDivisionIndex] = useState(initialDivision);
  const division = browserDivisions[divisionIndex] ?? browserDivisions[0];
  const [selectedClub, setSelectedClub] = useState(targetClub ?? managedClub);
  const [selectedPlayer, setSelectedPlayer] = useState<EconomyPlayer | null>(
    null,
  );
  const [bidMillions, setBidMillions] = useState(0.1);
  const [submitting, setSubmitting] = useState(false);
  const [feedback, setFeedback] = useState("");
  const clubs = division?.clubs ?? [];
  const activeClub = clubs.some((club) => club.club_name === selectedClub)
    ? selectedClub
    : (clubs[0]?.club_name ?? managedClub);
  const activeClubRow = clubs.find(
    (club) => club.club_name === activeClub,
  )?.row;
  const squad = orderSquad(
    [
      ...economy.squad_contracts,
      ...economy.market,
      ...economy.youth_players,
    ].filter((player) => player.club_name === activeClub),
  );
  const availableFunds = economy.finance.available_transfer_funds_minor_units;
  const maximumBidMillions = selectedPlayer
    ? bidSliderMaximum(selectedPlayer.valuation_minor_units, availableFunds)
    : Math.max(0.1, availableFunds / 100_000_000);
  const bidMinorUnits = Math.round(bidMillions * 100_000_000);
  const bidExceedsFunds = bidMinorUnits > availableFunds;
  const clubPosition = activeClubRow
    ? clubs.findIndex((club) => club.club_name === activeClub)
    : -1;
  const finances = economy.club_finances[activeClub];
  const activeClubDirectory = economy.club_directory.find(
    (club) => club.name === activeClub,
  );
  const europeanClubGroups = clubsGroupedByCountry(
    economy.club_directory.filter(
      (club) => club.division === "European non-league",
    ),
  );
  const activeClubIsPlayable = ![
    "European non-league",
    "English non-league",
  ].includes(activeClubDirectory?.division ?? "");
  const pendingApproach = living?.job_search.approaches.find(
    (approach) =>
      approach.club_name === activeClub && approach.status === "pending",
  );
  const hasOpenVacancy = living?.vacancies.includes(activeClub) ?? false;
  const activeOffer = living?.job_search.offer;

  function openPlayer(player: EconomyPlayer) {
    setSelectedPlayer(player);
    setBidMillions(
      clampBidMillions(
        player.asking_price_minor_units / 100_000_000,
        bidSliderMaximum(player.valuation_minor_units, availableFunds),
      ),
    );
    setFeedback("");
  }

  async function makeOffer(player: EconomyPlayer) {
    if (!canBidForPlayer(player.age)) {
      setFeedback("Players under 18 cannot be approached with a transfer bid.");
      return;
    }
    if (bidExceedsFunds) {
      setFeedback(
        `Offer exceeds your available transfer funds by ${money(bidMinorUnits - availableFunds)}. Reduce the bid before submitting.`,
      );
      return;
    }
    setSubmitting(true);
    setFeedback("Submitting offer…");
    let failureMessage = "";
    const result = await command(
      {
        operation: "bid",
        player_key: player.selection_key,
        amount_minor_units: bidMinorUnits,
      },
      (message) => {
        failureMessage = message;
        setFeedback(message);
      },
    );
    setSubmitting(false);
    if (!result) {
      if (!failureMessage) setFeedback("The offer could not be completed.");
      return;
    }
    const outcome = [...result.finance.pending_bids]
      .reverse()
      .find((bid) => bid.player_key === player.selection_key);
    setFeedback(
      outcome?.status === "contract_pending"
        ? "Offer accepted — continue to contract negotiations."
        : bidRejectionMessage(outcome?.rejection_reason),
    );
  }

  return (
    <>
      <WindowTitle number="02C" title="Clubs & player scouting" />
      <div className="filter-bar" aria-label="Browse divisions">
        {browserDivisions.map((candidate, index) => (
          <button
            key={candidate.name}
            aria-pressed={divisionIndex === index}
            onClick={() => {
              setDivisionIndex(index);
              setSelectedClub(candidate.clubs[0]?.club_name ?? managedClub);
              setSelectedPlayer(null);
            }}
          >
            {candidate.name} ({candidate.clubs.length})
          </button>
        ))}
      </div>
      {division?.name === "Non League Europe" && (
        <label className="european-club-selector">
          SELECT EUROPEAN CLUB BY COUNTRY
          <select
            value={activeClub}
            onChange={(event) => {
              setSelectedClub(event.target.value);
              setSelectedPlayer(null);
            }}
          >
            {europeanClubGroups.map((group) => (
              <optgroup key={group.country} label={group.country}>
                {group.clubs.map((club) => (
                  <option key={club.name} value={club.name}>
                    {club.name}
                  </option>
                ))}
              </optgroup>
            ))}
          </select>
        </label>
      )}
      <div className="club-browser-layout">
        <aside
          className="club-browser-list"
          aria-label={`${division?.name} clubs`}
        >
          {clubs.map((club, index) => (
            <button
              key={club.club_name}
              aria-current={activeClub === club.club_name ? "page" : undefined}
              onClick={() => {
                setSelectedClub(club.club_name);
                setSelectedPlayer(null);
              }}
            >
              <span>{index + 1}</span>
              {club.club_name}
              {club.club_name === managedClub && <small>MY CLUB</small>}
            </button>
          ))}
        </aside>
        <section className="club-browser-squad">
          <header>
            <div>
              <small>{division?.name}</small>
              <h2>{activeClub}</h2>
            </div>
            <span>{squad.length} PLAYERS</span>
          </header>
          <div className="club-browser-summary">
            <span>
              COUNTRY <strong>{activeClubDirectory?.country ?? "—"}</strong>
            </span>
            <span>
              DIVISION <strong>{division?.name}</strong>
            </span>
            <span>
              REPUTATION{" "}
              <strong>{activeClubDirectory?.reputation ?? "—"}</strong>
            </span>
            <span>
              DEFAULT FORMATION{" "}
              <strong>
                {activeClubDirectory?.default_formation.replace(
                  "-standard",
                  " Standard",
                ) ?? "—"}
              </strong>
            </span>
            <span>
              LEAGUE POSITION{" "}
              <strong>{clubPosition >= 0 ? clubPosition + 1 : "—"}</strong>
            </span>
            {finances && (
              <>
                <span>
                  BALANCE <strong>{money(finances.balance_minor_units)}</strong>
                </span>
                <span>
                  TRANSFER BUDGET{" "}
                  <strong>
                    {budgetMoney(finances.transfer_budget_minor_units)}
                  </strong>
                </span>
                <span>
                  AVAILABLE FUNDS{" "}
                  <strong>
                    {budgetMoney(finances.available_transfer_funds_minor_units)}
                  </strong>
                </span>
                <span>
                  WAGE BUDGET{" "}
                  <strong>{money(finances.wage_budget_minor_units)}/wk</strong>
                </span>
                <span>
                  SQUAD VALUE{" "}
                  <strong>{money(finances.squad_value_minor_units)}</strong>
                </span>
              </>
            )}
          </div>
          {activeClubDirectory && (
            <section className="club-tactics-summary" aria-label="Club tactics">
              <header>DEFAULT TEAM TACTICS</header>
              <dl>
                {tacticOptions.map((tactic) => (
                  <div key={tactic.key}>
                    <dt>{tactic.label}</dt>
                    <dd>
                      {tacticLabel(
                        tactic.key,
                        activeClubDirectory.default_tactics[tactic.key],
                      )}
                    </dd>
                  </div>
                ))}
              </dl>
            </section>
          )}
          <CompletedSeasonHistory
            title="Club history"
            history={activeClubRow?.records?.season_history ?? []}
          />
          {activeClubIsPlayable && pendingApproach && (
            <aside className="club-approach-banner">
              <div>
                <small>JOB APPROACH RECEIVED</small>
                <strong>{pendingApproach.objective}</strong>
                {finances && (
                  <span
                    className={
                      finances.available_wage_budget_minor_units < 0
                        ? "negative"
                        : "positive"
                    }
                  >
                    WAGE BUDGET REMAINING ·{" "}
                    {money(finances.available_wage_budget_minor_units)}/wk
                  </span>
                )}
              </div>
              <div className="club-approach-actions">
                <button
                  onClick={() =>
                    void respondToApproach({
                      operation: "respond-approach",
                      approach_id: pendingApproach.approach_id,
                      approach_club_name: pendingApproach.club_name,
                      accept: true,
                    })
                  }
                >
                  ACCEPT APPROACH
                </button>
                <button
                  className="secondary"
                  onClick={() =>
                    void respondToApproach({
                      operation: "respond-approach",
                      approach_id: pendingApproach.approach_id,
                      approach_club_name: pendingApproach.club_name,
                      accept: false,
                    })
                  }
                >
                  DECLINE
                </button>
              </div>
            </aside>
          )}
          {activeClubIsPlayable &&
            living &&
            activeClub !== living.manager.club_name && (
              <aside className="club-approach-banner">
                <div>
                  <small>
                    {hasOpenVacancy
                      ? "OPEN MANAGER POSITION"
                      : "MANAGER APPLICATION"}
                  </small>
                  <strong>Apply to manage {activeClub}</strong>
                  {living.job_search.last_outcome?.startsWith(
                    `${activeClub} `,
                  ) && <p role="status">{living.job_search.last_outcome}</p>}
                </div>
                <div className="club-approach-actions">
                  <button
                    disabled={Boolean(activeOffer)}
                    onClick={() =>
                      void respondToApproach({
                        operation: "apply-job",
                        club_name: activeClub,
                      })
                    }
                  >
                    {activeOffer?.club_name === activeClub
                      ? "JOB OFFER AWAITING DECISION"
                      : activeOffer
                        ? "DECIDE CURRENT OFFER"
                        : "APPLY FOR ROLE"}
                  </button>
                </div>
              </aside>
            )}
          <div className="club-player-grid">
            {squad.map((player) => (
              <button
                key={player.selection_key}
                onClick={() => openPlayer(player)}
              >
                <span>{positionShorthand(player.position)}</span>
                <strong>{player.name}</strong>
                <small>
                  {player.age} ·{" "}
                  {player.age < 18 ? "SKILLS ONLY" : player.skill}
                </small>
              </button>
            ))}
          </div>
        </section>
      </div>
      {selectedPlayer && (
        <div
          className="player-modal-backdrop"
          role="presentation"
          onMouseDown={(event) => {
            if (event.target === event.currentTarget) setSelectedPlayer(null);
          }}
        >
          <PlayerProfileDialog
            age={selectedPlayer.age}
            close={() => setSelectedPlayer(null)}
            contract={
              <PlayerContractDetails
                command={command}
                player={selectedPlayer}
                withdrawalLocked={
                  economy.finance.cash_minor_units <
                  -economy.finance.overdraft_limit_minor_units
                }
              />
            }
            label={`${selectedPlayer.club_name} · PLAYER PROFILE`}
            name={selectedPlayer.name}
            information={
              <>
                <p>
                  {positionShorthand(selectedPlayer.position)} ·{" "}
                  {selectedPlayer.position} · Age {selectedPlayer.age} ·{" "}
                  {selectedPlayer.country}
                </p>
                {selectedPlayer.age < 18 ? (
                  <p className="youth-rating-hidden">
                    OVERALL HIDDEN · USE SKILL BARS
                  </p>
                ) : (
                  <SkillWord value={selectedPlayer.skill} />
                )}
                <SeasonSummary
                  position={selectedPlayer.position}
                  statistics={selectedPlayer.statistics}
                />
                <div className="club-player-value">
                  <span>
                    VALUATION{" "}
                    <strong>
                      {displayedPlayerValuation(
                        selectedPlayer.age,
                        money(selectedPlayer.valuation_minor_units),
                      )}
                    </strong>
                  </span>
                  {!selectedPlayer.is_owned && (
                    <span>
                      {selectedPlayer.listed
                        ? "LISTED PRICE"
                        : "ESTIMATED ASKING PRICE"}{" "}
                      <strong>
                        {displayedPlayerValuation(
                          selectedPlayer.age,
                          money(selectedPlayer.asking_price_minor_units),
                        )}
                      </strong>
                    </span>
                  )}
                </div>
                {!selectedPlayer.is_owned && (
                  <SigningEligibilityNotice
                    eligibility={selectedPlayer.signing_eligibility}
                  />
                )}
                {!selectedPlayer.is_owned &&
                  canBidForPlayer(selectedPlayer.age) && (
                    <div className="club-player-offer">
                      {!selectedPlayer.listed && (
                        <p>
                          The club does not want to sell. A premium may change
                          their mind.
                        </p>
                      )}
                      <label className="player-bid-amount">
                        OFFER (£ MILLIONS)
                        <input
                          type="range"
                          min="0.1"
                          max={maximumBidMillions}
                          step="0.1"
                          value={bidMillions}
                          onChange={(event) =>
                            setBidMillions(Number(event.target.value))
                          }
                        />
                        <output>£{bidMillions.toFixed(1)}m</output>
                      </label>
                      <p className="club-offer-budget">
                        AVAILABLE TRANSFER FUNDS · {money(availableFunds)}
                      </p>
                      {bidExceedsFunds && (
                        <p className="finance-warning" role="alert">
                          WARNING · THIS OFFER IS{" "}
                          {money(bidMinorUnits - availableFunds)} ABOVE YOUR
                          AVAILABLE FUNDS
                        </p>
                      )}
                      <button
                        disabled={
                          submitting ||
                          economy.finance.embargo ||
                          selectedPlayer.signing_eligibility?.eligible === false
                        }
                        onClick={() => void makeOffer(selectedPlayer)}
                      >
                        {submitting ? "SUBMITTING…" : "MAKE OFFER"}
                      </button>
                      {feedback && (
                        <p
                          className={`bid-feedback${feedback.startsWith("Offer rejected:") ? " bid-feedback-rejected" : ""}`}
                          role={
                            feedback.startsWith("Offer rejected:")
                              ? "alert"
                              : "status"
                          }
                        >
                          {feedback}
                        </p>
                      )}
                    </div>
                  )}
                {!selectedPlayer.is_owned &&
                  !canBidForPlayer(selectedPlayer.age) && (
                    <p className="club-offer-budget">
                      TRANSFER BIDS BECOME AVAILABLE WHEN THE PLAYER TURNS 18
                    </p>
                  )}
              </>
            }
            skills={<SkillBreakdown skills={selectedPlayer.skills} />}
            scoutReport={
              <ScoutReportView report={selectedPlayer.scout_report} />
            }
            transferHistory={
              <TransferHistoryTab history={selectedPlayer.transfer_history} />
            }
            playerHistory={
              <PlayerHistoryTab history={selectedPlayer.player_history} />
            }
          />
        </div>
      )}
    </>
  );
}

function SigningEligibilityNotice({
  eligibility,
}: {
  eligibility?: SigningEligibility;
}) {
  if (!eligibility) return null;
  return !eligibility.eligible ? (
    <p className="finance-warning">
      SIGNING RESTRICTION · {eligibility.reason}
    </p>
  ) : eligibility.reputation_concern ? (
    <p className="selection-advice">
      REPUTATION CONCERN · The player may need more convincing during contract
      talks.
    </p>
  ) : null;
}

function MarketPrice({
  label,
  value,
  fit,
}: {
  label: string;
  value: string;
  fit?: ReturnType<typeof budgetFit>;
}) {
  return (
    <div className={fit ? `market-price-${fit}` : undefined}>
      <dt>{label}</dt>
      <dd>
        {value}
        {fit && (
          <small>
            {fit === "over"
              ? "Over budget"
              : fit === "close"
                ? "Close to limit"
                : "Comfortable"}
          </small>
        )}
      </dd>
    </div>
  );
}

function TransferShortlist({
  economy,
  formation,
  command,
  processing,
  pendingKey,
}: {
  economy: Economy;
  formation: string;
  command: (command: Record<string, unknown>) => Promise<Economy | null>;
  processing: boolean;
  pendingKey: unknown;
}) {
  const roles = [
    ...new Set(formationSlots(formation).map((slot) => slot.role)),
  ];
  const [role, setRole] = useState(
    roles.find((role) => ["Striker", "Centre forward"].includes(role)) ??
      roles[0],
  );
  const activeRole = roles.includes(role) ? role : roles[0];
  const targets = economy.shortlist ?? [];
  return (
    <section
      className="transfer-shortlist"
      aria-labelledby="transfer-shortlist-title"
    >
      <SpendingPower finance={economy.finance} />
      <header className="shortlist-toolbar">
        <div>
          <h2 id="transfer-shortlist-title">Transfer shortlist</h2>
          <p>{targets.length} of 6 targets saved</p>
        </div>
        {targets.length > 0 && (
          <label>
            Compare for role
            <select
              value={activeRole}
              onChange={(event) => setRole(event.target.value)}
            >
              {roles.map((role) => (
                <option key={role}>{role}</option>
              ))}
            </select>
          </label>
        )}
      </header>
      {targets.length === 0 ? (
        <p className="empty-state">
          Shortlist players from Listed, Scouting or Free Agents to compare them
          here.
        </p>
      ) : (
        <>
          <p className="shortlist-note">
            Up-front costs include signing and agent fees. Each forecast assumes
            you sign that player alone.
          </p>
          <div className="market-player-grid">
            {targets.map((player) => {
              const costs = player.available
                ? shortlistBudgetAfter(
                    player as ShortlistCosts,
                    economy.finance,
                  )
                : null;
              return (
                <article className="market-player-card" key={player.key}>
                  <header className="market-player-header">
                    <div>
                      <h3>{player.name}</h3>
                      <p>{player.position}</p>
                    </div>
                    <button
                      className="market-quiet-action"
                      aria-label={`Remove ${player.name} from shortlist`}
                      disabled={processing}
                      aria-busy={pendingKey === player.key}
                      onClick={() =>
                        void command({
                          operation: "remove-shortlist-player",
                          shortlist_key: player.key,
                        })
                      }
                    >
                      {pendingKey === player.key ? "Removing…" : "Remove"}
                    </button>
                  </header>
                  {player.restriction && (
                    <p className="finance-warning">{player.restriction}</p>
                  )}
                  <dl className="market-prices">
                    <div>
                      <dt>Role fit</dt>
                      <dd>
                        {player.available
                          ? positionSuitability(
                              player.position ?? "",
                              activeRole,
                              formation,
                              player.selection_key ?? undefined,
                              player.skill,
                            )
                          : "Unavailable"}
                      </dd>
                    </div>
                    <div>
                      <dt>Fitness</dt>
                      <dd>{player.condition ?? "—"}</dd>
                    </div>
                  </dl>
                  <div className="shortlist-costs">
                    <h4>
                      {player.quoted ? "Negotiation terms" : "Estimated costs"}
                      {costs && ` · ${player.years}-year deal`}
                    </h4>
                    <dl className="market-prices">
                      <MarketPrice
                        label="Up front"
                        value={costs ? money(costs.upfront) : "—"}
                      />
                      <MarketPrice
                        label="Wage / wk"
                        value={
                          player.weekly_wage !== undefined
                            ? money(player.weekly_wage)
                            : "—"
                        }
                      />
                      <MarketPrice
                        label="Total"
                        value={costs ? money(costs.commitment) : "—"}
                      />
                    </dl>
                    <h4>Finances after signing</h4>
                    <dl className="market-prices">
                      <MarketPrice
                        label="Cash balance"
                        value={costs ? money(costs.cashAfter) : "—"}
                      />
                      <MarketPrice
                        label="Transfer budget"
                        value={costs ? money(costs.transferBudgetAfter) : "—"}
                      />
                      <MarketPrice
                        label="Available to spend"
                        value={costs ? money(costs.fundsAfter) : "—"}
                        fit={costs && costs.fundsAfter < 0 ? "over" : undefined}
                      />
                      <MarketPrice
                        label="Wage room / wk"
                        value={costs ? money(costs.wageRoomAfter) : "—"}
                        fit={
                          costs && costs.wageRoomAfter < 0 ? "over" : undefined
                        }
                      />
                    </dl>
                  </div>
                </article>
              );
            })}
          </div>
        </>
      )}
    </section>
  );
}

function Market({
  reviewOffers,
  reviewBusy = false,
  decisionsOnly = false,
  economy,
  command,
  processing,
  pendingCommand,
  section,
  setSection,
  formation,
}: {
  reviewOffers?: () => void;
  reviewBusy?: boolean;
  decisionsOnly?: boolean;
  economy: Economy;
  formation: string;
  command: (
    command: Record<string, unknown>,
    onError?: (message: string) => void,
  ) => Promise<Economy | null>;
  processing: boolean;
  pendingCommand?: Record<string, unknown> | null;
  returnToOffice: () => void;
  section: MarketSection;
  setSection: (section: MarketSection) => void;
}) {
  const shortlistKeys = new Set(
    (economy.shortlist ?? []).map((player) => player.key),
  );
  function shortlistButton(key: string, name: string) {
    const shortlisted = shortlistKeys.has(key);
    const saving = pendingCommand?.shortlist_key === key;
    return (
      <button
        className="market-quiet-action market-shortlist-toggle"
        aria-label={`Shortlist ${name}`}
        aria-pressed={shortlisted}
        aria-busy={saving}
        disabled={processing}
        onClick={() =>
          void command({
            operation: shortlisted
              ? "remove-shortlist-player"
              : "shortlist-player",
            shortlist_key: key,
          })
        }
      >
        <span aria-hidden="true">{shortlisted ? "★" : "☆"}</span>{" "}
        {saving ? "Saving…" : "Shortlist"}
      </button>
    );
  }
  const [amount, setAmount] = useState(2000000);
  const [renewalYears, setRenewalYears] = useState(3);
  const [renewalPlayer, setRenewalPlayer] = useState<EconomyPlayer | null>(
    null,
  );
  const [renewalOutcome, setRenewalOutcome] = useState<
    Economy["finance"]["last_contract_outcome"] | null
  >(null);
  const [renewalSubmitting, setRenewalSubmitting] = useState(false);
  const [releasePlayer, setReleasePlayer] = useState<EconomyPlayer | null>(
    null,
  );
  const [releaseSubmitting, setReleaseSubmitting] = useState(false);
  const [bidAmounts, setBidAmounts] = useState<Record<number, number>>({});
  const [contractWages, setContractWages] = useState<Record<string, number>>(
    {},
  );
  const [signingFees, setSigningFees] = useState<Record<string, number>>({});
  const [agentFees, setAgentFees] = useState<Record<string, number>>({});
  const [contractYears, setContractYears] = useState<Record<string, number>>(
    {},
  );
  const [promisedRoles, setPromisedRoles] = useState<Record<string, string>>(
    {},
  );
  const listingWithdrawalLocked =
    economy.finance.cash_minor_units <
    -economy.finance.overdraft_limit_minor_units;
  const [listedTypeFilter, setListedTypeFilter] = useState("All");
  const [listedPositionFilter, setListedPositionFilter] = useState("All");
  const [listedAgeFilter, setListedAgeFilter] = useState<ListedAgeBand>("All");
  const [listedAbilityFilter, setListedAbilityFilter] = useState("All");
  const [listedPriceFilter, setListedPriceFilter] =
    useState<ListedPriceBand>("All");
  const [scoutingPosition, setScoutingPosition] = useState("All");
  const [scoutingAge, setScoutingAge] = useState<ScoutingAgeBand>("All");
  const [scoutingOrigin, setScoutingOrigin] = useState<ScoutingOrigin>("All");
  const [scoutingAbility, setScoutingAbility] = useState("All");
  const [freeAgentPosition, setFreeAgentPosition] = useState("All");
  const [freeAgentAge, setFreeAgentAge] = useState<ScoutingAgeBand>("All");
  const [freeAgentOrigin, setFreeAgentOrigin] = useState<ScoutingOrigin>("All");
  const [freeAgentAbility, setFreeAgentAbility] = useState("All");
  const [freeAgentPage, setFreeAgentPage] = useState(1);
  const [scoutingOfferPlayer, setScoutingOfferPlayer] =
    useState<EconomyPlayer | null>(null);
  const [submittingBid, setSubmittingBid] = useState<number | null>(null);
  const [bidFeedback, setBidFeedback] = useState<Record<number, string>>({});
  const [respondingOfferKeys, setRespondingOfferKeys] = useState<Set<string>>(
    new Set(),
  );
  const respondingOfferKeysRef = useRef(new Set<string>());
  const [resolvedOfferKeys, setResolvedOfferKeys] = useState<Set<string>>(
    new Set(),
  );
  const [selectedPlayer, setSelectedPlayer] = useState<{
    key: string;
    signing_eligibility?: SigningEligibility;
    name: string;
    position: string;
    age: number;
    country: string;
    club: string;
    skill: string;
    skills: SkillProfile;
    scout_report: ScoutReport;
    statistics?: Player["statistics"];
    transfer_history?: TransferHistoryEntry[] | null;
    player_history?: PlayerHistoryEntry[] | null;
  } | null>(null);
  useEffect(() => {
    if (!selectedPlayer) return;
    const closeOnEscape = (event: globalThis.KeyboardEvent) => {
      if (event.key === "Escape") setSelectedPlayer(null);
    };
    window.addEventListener("keydown", closeOnEscape);
    return () => window.removeEventListener("keydown", closeOnEscape);
  }, [selectedPlayer]);
  async function respondToOffer(
    offerKey: string,
    operation: "accept-offer" | "reject-offer",
  ) {
    if (respondingOfferKeysRef.current.has(offerKey)) return;
    respondingOfferKeysRef.current.add(offerKey);
    setRespondingOfferKeys((current) => new Set(current).add(offerKey));
    const updated = await command(
      { operation, offer_key: offerKey },
      (message) => {
        if (message === "OFFER ALREADY RESOLVED") {
          setResolvedOfferKeys((current) => new Set(current).add(offerKey));
        }
      },
    );
    setRespondingOfferKeys((current) => {
      const next = new Set(current);
      next.delete(offerKey);
      return next;
    });
    respondingOfferKeysRef.current.delete(offerKey);
    if (updated) {
      setResolvedOfferKeys((current) => {
        const next = new Set(current);
        next.delete(offerKey);
        return next;
      });
    }
  }
  async function submitRenewal() {
    if (!renewalPlayer || renewalSubmitting) return;
    setRenewalSubmitting(true);
    const updated = await command({
      operation: "renew",
      player_key: renewalPlayer.selection_key,
      weekly_wage_minor_units: amount,
      signing_fee_minor_units:
        renewalPlayer.renewal.minimum_signing_fee_minor_units,
      years: renewalYears,
    });
    if (updated?.finance.last_contract_outcome) {
      const outcome = updated.finance.last_contract_outcome;
      if (outcome.status === "agreed") {
        setRenewalPlayer(null);
        setRenewalOutcome(null);
      } else {
        setRenewalOutcome(outcome);
        const refreshed = updated.squad_contracts.find(
          (player) => player.selection_key === renewalPlayer.selection_key,
        );
        if (refreshed) setRenewalPlayer(refreshed);
      }
    }
    setRenewalSubmitting(false);
  }

  async function confirmPlayerRelease() {
    if (!releasePlayer || releaseSubmitting) return;
    setReleaseSubmitting(true);
    const updated = await command({
      operation: "release-player",
      player_key: releasePlayer.selection_key,
    });
    setReleaseSubmitting(false);
    if (updated) setReleasePlayer(null);
  }
  const listed = orderSquad(
    economy.market.filter(
      (player) =>
        player.listed &&
        matchesListedPlayerFilters(
          player.position,
          listedTypeFilter,
          listedPositionFilter,
        ) &&
        matchesListedMarketFilters(player, {
          age: listedAgeFilter,
          ability: listedAbilityFilter,
          price: listedPriceFilter,
        }),
    ),
  );
  const listedAbilities = [
    "All",
    ...new Set(
      economy.market
        .filter((player) => player.listed)
        .map((player) => player.skill)
        .sort(
          (left, right) =>
            filledSkillSegments(right) - filledSkillSegments(left),
        ),
    ),
  ];
  const scoutablePlayers = [...economy.market, ...economy.youth_players];
  const managedClub = economy.squad_contracts[0]?.club_name;
  const domesticCountry =
    economy.club_directory.find((club) => club.name === managedClub)?.country ??
    "England";
  const scoutingPositions = [
    "All",
    ...new Set(scoutablePlayers.map((player) => player.position).sort()),
  ];
  const scoutingAbilities = [
    "All",
    ...new Set(
      scoutablePlayers
        .map((player) => player.skill)
        .sort(
          (left, right) =>
            filledSkillSegments(right) - filledSkillSegments(left),
        ),
    ),
  ];
  const scoutingResults = orderSquad(
    scoutablePlayers.filter((player) =>
      matchesScoutingFilters(player, {
        position: scoutingPosition,
        age: scoutingAge,
        origin: scoutingOrigin,
        ability: scoutingAbility,
        domesticCountry,
      }),
    ),
  );
  const freeAgentPositions = [
    "All",
    ...new Set(economy.free_agents.map((player) => player.position).sort()),
  ];
  const freeAgentAbilities = [
    "All",
    ...new Set(
      economy.free_agents
        .map((player) => player.skill)
        .sort(
          (left, right) =>
            filledSkillSegments(right) - filledSkillSegments(left),
        ),
    ),
  ];
  const filteredFreeAgents = economy.free_agents
    .filter((player) =>
      matchesScoutingFilters(player, {
        position: freeAgentPosition,
        age: freeAgentAge,
        origin: freeAgentOrigin,
        ability: freeAgentAbility,
        domesticCountry,
      }),
    )
    .sort(
      (left, right) =>
        left.position.localeCompare(right.position) ||
        left.name.localeCompare(right.name),
    );
  const freeAgentResults = paginateMarketResults(
    filteredFreeAgents,
    freeAgentPage,
  );
  const maximumBidMillions = Math.max(
    0.1,
    economy.finance.available_transfer_funds_minor_units / 100_000_000,
  );
  const scoutingOfferMaximum = scoutingOfferPlayer
    ? bidSliderMaximum(
        scoutingOfferPlayer.valuation_minor_units,
        economy.finance.available_transfer_funds_minor_units,
      )
    : 0.1;
  const scoutingOfferMillions = scoutingOfferPlayer
    ? clampBidMillions(
        bidAmounts[scoutingOfferPlayer.selection_key] ??
          initialBidMillions(scoutingOfferPlayer.asking_price_minor_units),
        scoutingOfferMaximum,
      )
    : 0.1;
  const squadPlayersByKey = new Map(
    economy.squad_contracts.map((player) => [player.selection_key, player]),
  );

  async function submitBid(player: EconomyPlayer) {
    if (
      !canBidForPlayer(player.age) ||
      player.signing_eligibility?.eligible === false
    ) {
      setBidFeedback((current) => ({
        ...current,
        [player.selection_key]:
          "Players under 18 cannot be approached with a transfer bid.",
      }));
      return;
    }
    const sliderMaximum = bidSliderMaximum(
      player.valuation_minor_units,
      economy.finance.available_transfer_funds_minor_units,
    );
    const amountMillions =
      bidAmounts[player.selection_key] ??
      initialBidMillions(player.valuation_minor_units);
    const amountMinorUnits = Math.round(amountMillions * 100_000_000);
    if (!Number.isFinite(amountMinorUnits) || amountMinorUnits <= 0) {
      setBidFeedback((current) => ({
        ...current,
        [player.selection_key]: "Choose a valid bid amount.",
      }));
      return;
    }

    setSubmittingBid(player.selection_key);
    setBidFeedback((current) => ({
      ...current,
      [player.selection_key]: "Submitting bid…",
    }));
    let failureMessage = "";
    const result = await command(
      {
        operation: "bid",
        player_key: player.selection_key,
        amount_minor_units: amountMinorUnits,
      },
      (message) => {
        failureMessage = message;
        setBidFeedback((current) => ({
          ...current,
          [player.selection_key]: message,
        }));
      },
    );
    setSubmittingBid(null);
    if (!result) {
      if (!failureMessage) {
        setBidFeedback((current) => ({
          ...current,
          [player.selection_key]: "Bid failed. See the club message above.",
        }));
      }
      return;
    }

    const outcome = [...result.finance.pending_bids]
      .reverse()
      .find((bid) => bid.player_key === player.selection_key);
    if (bidShouldOpenNegotiations(outcome?.status)) {
      setScoutingOfferPlayer(null);
      setSelectedPlayer(null);
      setSection("negotiations");
      return;
    }
    if (outcome?.status === "rejected") {
      const improvedBid = Math.min(
        sliderMaximum,
        Math.ceil(Math.max(amountMillions + 0.1, amountMillions * 1.1) * 10) /
          10,
      );
      setBidAmounts((current) => ({
        ...current,
        [player.selection_key]: improvedBid,
      }));
    }
    setBidFeedback((current) => ({
      ...current,
      [player.selection_key]:
        outcome?.status === "contract_pending"
          ? "Bid accepted — continue to contract talks."
          : `${bidRejectionMessage(outcome?.rejection_reason)} ${
              sliderMaximum > amountMillions
                ? "The slider suggests a higher bid. The selling club has not agreed to that price."
                : "More available transfer funds are needed to improve it."
            }`,
    }));
  }
  const expiredContractPlayers = orderSquad(
    economy.squad_contracts.filter((player) => player.renewal.expired),
  );
  const expiredContractNames = new Intl.ListFormat("en-GB", {
    style: "long",
    type: "conjunction",
  }).format(expiredContractPlayers.map((player) => player.name));
  return (
    <>
      {decisionsOnly ? (
        <h2>Contract renewals</h2>
      ) : (
        <WindowTitle number="07" title="Transfer market & contracts" />
      )}
      {!decisionsOnly && (
        <nav
          className="filter-bar market-section-tabs"
          aria-label="Transfer market sections"
        >
          {(
            [
              "listed",
              "scouting",
              "shortlist",
              "negotiations",
              "free",
              "contracts",
              "offers",
            ] as const
          ).map((item) => (
            <button
              key={item}
              aria-pressed={section === item}
              onClick={() => setSection(item)}
            >
              {item === "free" ? "FREE AGENTS" : item.toUpperCase()}
            </button>
          ))}
        </nav>
      )}
      {section === "shortlist" && (
        <TransferShortlist
          economy={economy}
          formation={formation}
          command={command}
          processing={processing}
          pendingKey={pendingCommand?.shortlist_key}
        />
      )}
      {renewalPlayer && (
        <div className="player-modal-backdrop" role="presentation">
          <section
            className="transfer-player-detail player-modal contract-renewal-modal"
            role="dialog"
            aria-modal="true"
            aria-labelledby="contract-renewal-title"
          >
            <button
              className="detail-close"
              onClick={() => {
                setRenewalPlayer(null);
                setRenewalOutcome(null);
              }}
            >
              CLOSE ×
            </button>
            <small>CONTRACT NEGOTIATION</small>
            <h3 id="contract-renewal-title">{renewalPlayer.name}</h3>
            <p>
              {renewalPlayer.position} · AGE {renewalPlayer.age} · CURRENT WAGE{" "}
              {money(renewalPlayer.contract.weekly_wage_minor_units)}
            </p>
            <p>
              PLAYER DEMAND ·{" "}
              <strong>
                {money(renewalPlayer.renewal.minimum_weekly_wage_minor_units)} /
                WEEK
              </strong>
            </p>
            <p>
              OFFERS REMAINING ·{" "}
              {renewalOutcome?.attempts_remaining ??
                renewalPlayer.renewal.attempts_remaining}
            </p>
            <dl className="contract-comparison">
              <div>
                <dt>PLAYER DEMAND</dt>
                <dd>
                  {money(renewalPlayer.renewal.minimum_weekly_wage_minor_units)}
                  /wk
                </dd>
              </div>
              <div>
                <dt>YOUR OFFER</dt>
                <dd>{money(amount)}/wk</dd>
              </div>
              <div>
                <dt>WAGE ROOM AFTER</dt>
                <dd>
                  {money(
                    wageRoomAfterRenewal(
                      economy.finance.available_wage_budget_minor_units,
                      renewalPlayer.contract.weekly_wage_minor_units,
                      amount,
                    ),
                  )}
                  /wk
                </dd>
              </div>
            </dl>
            <SpendingPower finance={economy.finance} />
            {renewalPlayer.renewal.minimum_signing_fee_minor_units > 0 && (
              <div className="contract-signing-fee">
                <p>
                  AFTER RENEWAL · Cash{" "}
                  {money(
                    economy.finance.cash_minor_units -
                      renewalPlayer.renewal.minimum_signing_fee_minor_units,
                  )}{" "}
                  · Transfer budget{" "}
                  {budgetMoney(
                    economy.finance.transfer_budget_minor_units -
                      renewalPlayer.renewal.minimum_signing_fee_minor_units,
                  )}
                </p>

                <p>
                  SIGNING-ON FEE ·{" "}
                  <strong>
                    {money(
                      renewalPlayer.renewal.minimum_signing_fee_minor_units,
                    )}
                  </strong>
                </p>
                <p>
                  AVAILABLE SPENDING AFTER RENEWAL ·{" "}
                  <strong>
                    {money(
                      Math.max(
                        0,
                        economy.finance.available_transfer_funds_minor_units -
                          renewalPlayer.renewal.minimum_signing_fee_minor_units,
                      ),
                    )}
                  </strong>
                </p>
                {renewalPlayer.renewal.minimum_signing_fee_minor_units >
                  economy.finance.available_transfer_funds_minor_units && (
                  <p className="finance-warning" role="alert">
                    NOT ENOUGH AVAILABLE TRANSFER FUNDS
                  </p>
                )}
              </div>
            )}
            <label className="market-amount">
              WEEKLY WAGE
              <input
                type="range"
                aria-label="Weekly wage"
                aria-valuetext={`${money(amount)} per week`}
                min="50000"
                max={Math.max(
                  5000000,
                  economy.finance.wage_budget_minor_units,
                  renewalPlayer.renewal.minimum_weekly_wage_minor_units * 2,
                )}
                step="50000"
                value={amount}
                onChange={(event) => setAmount(Number(event.target.value))}
              />
              <span>{money(amount)}/week</span>
            </label>
            <label className="market-amount">
              CONTRACT LENGTH
              <input
                type="range"
                aria-label="Contract length"
                aria-valuetext={`${renewalYears} ${renewalYears === 1 ? "year" : "years"}, ${renewalYears * 52} games`}
                min="1"
                max="5"
                step="1"
                value={renewalYears}
                onChange={(event) =>
                  setRenewalYears(Number(event.target.value))
                }
              />
              <span>
                {renewalYears} years · {renewalYears * 52} games
              </span>
            </label>
            {renewalOutcome && (
              <p
                className={`contract-outcome ${renewalOutcome.status}`}
                role="status"
              >
                {renewalOutcome.message}
              </p>
            )}
            <button
              disabled={
                processing ||
                renewalSubmitting ||
                renewalOutcome?.status === "agreed" ||
                renewalOutcome?.status === "failed" ||
                renewalOutcome?.status === "released" ||
                renewalPlayer.renewal.minimum_signing_fee_minor_units >
                  economy.finance.available_transfer_funds_minor_units
              }
              aria-busy={renewalSubmitting}
              onClick={() => void submitRenewal()}
            >
              {renewalSubmitting
                ? "SAVING CONTRACT OFFER…"
                : "MAKE CONTRACT OFFER"}
            </button>
            {renewalPlayer.renewal.expired &&
              renewalOutcome?.status !== "released" &&
              renewalOutcome?.status !== "failed" &&
              renewalOutcome?.status !== "agreed" && (
                <button
                  className="danger-button"
                  disabled={renewalSubmitting}
                  onClick={() => {
                    setReleasePlayer(renewalPlayer);
                    setRenewalPlayer(null);
                    setRenewalOutcome(null);
                  }}
                >
                  RELEASE PLAYER
                </button>
              )}
          </section>
        </div>
      )}
      {releasePlayer && (
        <div
          className="player-modal-backdrop"
          role="presentation"
          onMouseDown={(event) => {
            if (event.target === event.currentTarget && !releaseSubmitting) {
              setReleasePlayer(null);
            }
          }}
        >
          <section
            className="transfer-player-detail player-modal contract-renewal-modal"
            role="dialog"
            aria-modal="true"
            aria-labelledby="player-release-title"
          >
            <button
              className="detail-close"
              disabled={releaseSubmitting}
              onClick={() => setReleasePlayer(null)}
            >
              CLOSE ×
            </button>
            <small>CONTRACT RELEASE</small>
            <h3 id="player-release-title">{releasePlayer.name}</h3>
            <p>
              Releasing this player immediately requires every remaining wage
              payment on the contract to be settled from the transfer budget.
              The player will leave the squad and become a free agent.
            </p>
            <div className="incoming-offer-values">
              <span>
                REMAINING CONTRACT
                <strong>
                  {releasePlayer.contract.games_remaining} games ×{" "}
                  {money(releasePlayer.contract.weekly_wage_minor_units)}
                </strong>
              </span>
              <span>
                RELEASE COST
                <strong>{money(releasePlayer.release_cost_minor_units)}</strong>
              </span>
              <span>
                TRANSFER BUDGET AFTER
                <strong>
                  {money(
                    economy.finance.transfer_budget_minor_units -
                      releasePlayer.release_cost_minor_units,
                  )}
                </strong>
              </span>
              <span>
                CLUB CASH AFTER
                <strong>
                  {money(
                    economy.finance.cash_minor_units -
                      releasePlayer.release_cost_minor_units,
                  )}
                </strong>
              </span>
            </div>
            {releasePlayer.release_cost_minor_units >
              economy.finance.available_transfer_funds_minor_units && (
              <p className="finance-warning" role="alert">
                INSUFFICIENT AVAILABLE TRANSFER FUNDS ·{" "}
                {money(economy.finance.available_transfer_funds_minor_units)}
                AVAILABLE
              </p>
            )}
            <p>Do you agree to pay the settlement and release the player?</p>
            <button
              className="danger-button"
              disabled={
                releaseSubmitting ||
                releasePlayer.release_cost_minor_units >
                  economy.finance.available_transfer_funds_minor_units
              }
              onClick={() => void confirmPlayerRelease()}
            >
              {releaseSubmitting ? "RELEASING…" : "CONFIRM RELEASE"}
            </button>
          </section>
        </div>
      )}
      {selectedPlayer && (
        <div
          className="player-modal-backdrop"
          role="presentation"
          onMouseDown={(event) => {
            if (event.target === event.currentTarget) setSelectedPlayer(null);
          }}
        >
          <PlayerProfileDialog
            age={selectedPlayer.age}
            close={() => setSelectedPlayer(null)}
            label="PLAYER DOSSIER"
            name={selectedPlayer.name}
            information={
              <>
                <p>
                  CLUB · <strong>{selectedPlayer.club}</strong>
                </p>
                <p>
                  {selectedPlayer.position} · {selectedPlayer.age} ·{" "}
                  {selectedPlayer.country}
                </p>
                {selectedPlayer.age < 18 ? (
                  <p className="youth-rating-hidden">
                    OVERALL HIDDEN · USE SKILL BARS
                  </p>
                ) : (
                  <SkillWord value={selectedPlayer.skill} />
                )}
                <SeasonSummary
                  position={selectedPlayer.position}
                  statistics={selectedPlayer.statistics}
                />
                <SigningEligibilityNotice
                  eligibility={selectedPlayer.signing_eligibility}
                />
              </>
            }
            skills={<SkillBreakdown skills={selectedPlayer.skills} />}
            scoutReport={
              <ScoutReportView report={selectedPlayer.scout_report} />
            }
            transferHistory={
              <TransferHistoryTab history={selectedPlayer.transfer_history} />
            }
            playerHistory={
              <PlayerHistoryTab history={selectedPlayer.player_history} />
            }
          />
        </div>
      )}
      {scoutingOfferPlayer && (
        <div
          className="player-modal-backdrop"
          role="presentation"
          onMouseDown={(event) => {
            if (event.target === event.currentTarget)
              setScoutingOfferPlayer(null);
          }}
        >
          <section
            className="transfer-player-detail player-modal scouting-offer-modal"
            role="dialog"
            aria-modal="true"
            aria-labelledby="scouting-offer-title"
          >
            <button
              className="detail-close"
              onClick={() => setScoutingOfferPlayer(null)}
            >
              CLOSE ×
            </button>
            <small>SCOUTING DEPARTMENT · TRANSFER OFFER</small>
            <SigningEligibilityNotice
              eligibility={scoutingOfferPlayer.signing_eligibility}
            />
            <h3 id="scouting-offer-title">{scoutingOfferPlayer.name}</h3>
            <p>
              {scoutingOfferPlayer.club_name} · {scoutingOfferPlayer.position} ·
              Age {scoutingOfferPlayer.age}
            </p>
            <p>
              VALUATION{" "}
              {displayedPlayerValuation(
                scoutingOfferPlayer.age,
                money(scoutingOfferPlayer.valuation_minor_units),
              )}{" "}
              · AVAILABLE FUNDS {money(maximumBidMillions * 100_000_000)}
            </p>
            <label className="player-bid-amount">
              OFFER (£ MILLIONS)
              <input
                type="range"
                min="0.1"
                max={scoutingOfferMaximum}
                step="0.1"
                value={scoutingOfferMillions}
                onChange={(event) =>
                  setBidAmounts((current) => ({
                    ...current,
                    [scoutingOfferPlayer.selection_key]: Number(
                      event.target.value,
                    ),
                  }))
                }
              />
              <output>£{scoutingOfferMillions.toFixed(1)}m</output>
            </label>
            <button
              disabled={
                economy.finance.embargo ||
                submittingBid !== null ||
                scoutingOfferPlayer.signing_eligibility?.eligible === false
              }
              onClick={() => void submitBid(scoutingOfferPlayer)}
            >
              {submittingBid === scoutingOfferPlayer.selection_key
                ? "SUBMITTING…"
                : "SUBMIT OFFER"}
            </button>
            {bidFeedback[scoutingOfferPlayer.selection_key] && (
              <p
                className={`bid-feedback${bidFeedback[scoutingOfferPlayer.selection_key].startsWith("Offer rejected:") ? " bid-feedback-rejected" : ""}`}
                aria-live="polite"
                role={
                  bidFeedback[scoutingOfferPlayer.selection_key].startsWith(
                    "Offer rejected:",
                  )
                    ? "alert"
                    : "status"
                }
              >
                {bidFeedback[scoutingOfferPlayer.selection_key]}
              </p>
            )}
          </section>
        </div>
      )}
      {section === "scouting" && (
        <>
          <MarketSpendingPower economy={economy} command={command} />
          <section className="scouting-filters" aria-label="Scouting filters">
            <label>
              POSITION
              <select
                value={scoutingPosition}
                onChange={(event) => setScoutingPosition(event.target.value)}
              >
                {scoutingPositions.map((position) => (
                  <option key={position}>{position}</option>
                ))}
              </select>
            </label>
            <label>
              AGE
              <select
                value={scoutingAge}
                onChange={(event) =>
                  setScoutingAge(event.target.value as ScoutingAgeBand)
                }
              >
                {scoutingAgeBands.map((age) => (
                  <option key={age}>{age}</option>
                ))}
              </select>
            </label>
            <label>
              ORIGIN
              <select
                value={scoutingOrigin}
                onChange={(event) =>
                  setScoutingOrigin(event.target.value as ScoutingOrigin)
                }
              >
                {(["All", "Domestic", "Foreign"] as const).map((origin) => (
                  <option key={origin}>{origin}</option>
                ))}
              </select>
            </label>
            <label>
              ABILITY
              <select
                value={scoutingAbility}
                onChange={(event) => setScoutingAbility(event.target.value)}
              >
                {scoutingAbilities.map((ability) => (
                  <option key={ability}>{ability}</option>
                ))}
              </select>
            </label>
          </section>
          <div className="semantic-table scouting-results">
            <table>
              <caption>
                Scouting results · {scoutingResults.length} players
              </caption>
              <thead>
                <tr>
                  <th>Player</th>
                  <th>Age</th>
                  <th>Ability</th>
                  <th>Contract</th>
                  <th>Wage</th>
                  <th>Club</th>
                  <th>Nationality</th>
                  <th>Actions</th>
                </tr>
              </thead>
              <tbody>
                {scoutingResults.length === 0 ? (
                  <tr>
                    <td colSpan={8}>NO PLAYERS MATCH THIS SCOUTING BRIEF</td>
                  </tr>
                ) : (
                  scoutingResults.map((player) => (
                    <tr key={player.selection_key}>
                      <th>
                        {player.name}
                        <SigningEligibilityNotice
                          eligibility={player.signing_eligibility}
                        />
                        {player.listed && (
                          <small className="listed-player-tag">LISTED</small>
                        )}
                      </th>
                      <td>{player.age}</td>
                      <td>{player.age < 18 ? "SKILLS ONLY" : player.skill}</td>
                      <td>
                        {player.contract.games_remaining === 0
                          ? "Expired"
                          : `${player.contract.games_remaining} games`}
                      </td>
                      <td>
                        {money(player.contract.weekly_wage_minor_units)}/wk
                      </td>
                      <td>{player.club_name}</td>
                      <td>{player.country}</td>
                      <td className="scouting-actions">
                        {shortlistButton(
                          `player-${player.selection_key}`,
                          player.name,
                        )}
                        <button
                          className="secondary-action"
                          onClick={() =>
                            setSelectedPlayer({
                              key: `scouting-${player.selection_key}`,
                              name: player.name,
                              position: player.position,
                              age: player.age,
                              country: player.country,
                              club: player.club_name,
                              skill: player.skill,
                              skills: player.skills,
                              scout_report: player.scout_report,
                              signing_eligibility: player.signing_eligibility,
                              statistics: player.statistics,
                              transfer_history: player.transfer_history,
                              player_history: player.player_history,
                            })
                          }
                        >
                          MORE INFO
                        </button>
                        <button
                          disabled={
                            economy.finance.embargo ||
                            !canBidForPlayer(player.age) ||
                            player.signing_eligibility?.eligible === false
                          }
                          title={
                            canBidForPlayer(player.age)
                              ? undefined
                              : "Transfer bids become available when the player turns 18."
                          }
                          onClick={() => {
                            setBidAmounts((current) => ({
                              ...current,
                              [player.selection_key]:
                                current[player.selection_key] ??
                                initialBidMillions(
                                  player.asking_price_minor_units,
                                ),
                            }));
                            setScoutingOfferPlayer(player);
                          }}
                        >
                          {canBidForPlayer(player.age)
                            ? "MAKE OFFER"
                            : "UNDER 18 · NO BID"}
                        </button>
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </>
      )}
      {section === "listed" && (
        <>
          <AssistantAdvicePanel
            needs={assessSquadNeeds(economy.squad_contracts)}
          />
          <MarketSpendingPower economy={economy} command={command} />
          <div
            className="filter-bar transfer-position-filter"
            aria-label="Listed player position filters"
          >
            {listedPlayerTypes.map((filter) => (
              <button
                key={filter}
                aria-pressed={listedTypeFilter === filter}
                onClick={() => {
                  setListedTypeFilter(filter);
                  setListedPositionFilter("All");
                }}
              >
                {filter}
              </button>
            ))}
          </div>
          {listedTypeFilter !== "All" && (
            <div
              className="filter-bar transfer-position-filter transfer-exact-position-filter"
              aria-label={`${listedTypeFilter} position filters`}
            >
              {["All", ...listedPositions(listedTypeFilter)].map((position) => (
                <button
                  key={position}
                  aria-pressed={listedPositionFilter === position}
                  onClick={() => setListedPositionFilter(position)}
                >
                  {position}
                </button>
              ))}
            </div>
          )}
          <section
            className="scouting-filters listed-market-filters"
            aria-label="Listed player filters"
          >
            <label>
              AGE
              <select
                value={listedAgeFilter}
                onChange={(event) =>
                  setListedAgeFilter(event.target.value as ListedAgeBand)
                }
              >
                {listedAgeBands.map((age) => (
                  <option key={age}>{age}</option>
                ))}
              </select>
            </label>
            <label>
              ABILITY
              <select
                value={listedAbilityFilter}
                onChange={(event) => setListedAbilityFilter(event.target.value)}
              >
                {listedAbilities.map((ability) => (
                  <option key={ability}>{ability}</option>
                ))}
              </select>
            </label>
            <label>
              PRICE
              <select
                value={listedPriceFilter}
                onChange={(event) =>
                  setListedPriceFilter(event.target.value as ListedPriceBand)
                }
              >
                {listedPriceBands.map((price) => (
                  <option key={price}>{price}</option>
                ))}
              </select>
            </label>
          </section>
          <div className="market-player-grid">
            {listed.length === 0 && (
              <div className="empty-state">
                NO LISTED PLAYERS MATCH THESE FILTERS
              </div>
            )}
            {listed.map((player) => {
              const sliderMaximum = bidSliderMaximum(
                player.valuation_minor_units,
                economy.finance.available_transfer_funds_minor_units,
              );
              const selectedBidMillions = clampBidMillions(
                bidAmounts[player.selection_key] ??
                  initialBidMillions(player.valuation_minor_units),
                sliderMaximum,
              );
              const availableWages =
                economy.finance.available_wage_budget_minor_units;
              const wageBudgetFit = budgetFit(
                player.projected_weekly_wage_minor_units,
                availableWages,
              );
              const valuationBudgetFit = budgetFit(
                player.valuation_minor_units,
                economy.finance.available_transfer_funds_minor_units,
              );
              const bidInputId = `market-bid-${player.selection_key}`;
              return (
                <article
                  className="market-player-card"
                  key={player.selection_key}
                >
                  <header className="market-player-header">
                    <div>
                      <h3>{player.name}</h3>
                      <small>{player.club_name}</small>
                    </div>
                    {shortlistButton(
                      `player-${player.selection_key}`,
                      player.name,
                    )}
                  </header>
                  <div className="market-player-meta">
                    <p>
                      {player.position} · Age {player.age} · {player.country}
                    </p>
                    <SkillWord value={player.skill} />
                  </div>
                  <SigningEligibilityNotice
                    eligibility={player.signing_eligibility}
                  />
                  <dl className="market-prices">
                    <MarketPrice
                      label="Valuation"
                      value={displayedPlayerValuation(
                        player.age,
                        money(player.valuation_minor_units),
                      )}
                      fit={valuationBudgetFit}
                    />
                    <MarketPrice
                      label="Projected wage"
                      value={`${money(player.projected_weekly_wage_minor_units)}/wk`}
                      fit={wageBudgetFit}
                    />
                  </dl>
                  <div className="market-bid">
                    <div className="market-bid-heading">
                      <label htmlFor={bidInputId}>Bid (£ millions)</label>
                      <output htmlFor={bidInputId}>
                        £{selectedBidMillions.toFixed(1)}m
                      </output>
                    </div>
                    <div className="market-bid-controls">
                      <button
                        type="button"
                        aria-label={`Reduce bid for ${player.name} by £0.1m`}
                        disabled={
                          !canBidForPlayer(player.age) ||
                          player.signing_eligibility?.eligible === false ||
                          selectedBidMillions <= 0.1
                        }
                        onClick={() =>
                          setBidAmounts((current) => ({
                            ...current,
                            [player.selection_key]: adjustBidMillions(
                              selectedBidMillions,
                              -0.1,
                              sliderMaximum,
                            ),
                          }))
                        }
                      >
                        −
                      </button>
                      <input
                        id={bidInputId}
                        type="range"
                        min="0.1"
                        max={sliderMaximum}
                        step="0.1"
                        value={selectedBidMillions}
                        disabled={
                          !canBidForPlayer(player.age) ||
                          player.signing_eligibility?.eligible === false
                        }
                        onChange={(event) =>
                          setBidAmounts((current) => ({
                            ...current,
                            [player.selection_key]: Number(event.target.value),
                          }))
                        }
                      />
                      <button
                        type="button"
                        aria-label={`Increase bid for ${player.name} by £0.1m`}
                        disabled={
                          !canBidForPlayer(player.age) ||
                          player.signing_eligibility?.eligible === false ||
                          selectedBidMillions >= sliderMaximum
                        }
                        onClick={() =>
                          setBidAmounts((current) => ({
                            ...current,
                            [player.selection_key]: adjustBidMillions(
                              selectedBidMillions,
                              0.1,
                              sliderMaximum,
                            ),
                          }))
                        }
                      >
                        +
                      </button>
                    </div>
                    <small>
                      £{maximumBidMillions.toFixed(1)}m available · £
                      {sliderMaximum.toFixed(1)}m bid limit
                    </small>
                  </div>
                  <div className="market-player-actions">
                    <button
                      className="market-quiet-action"
                      onClick={() =>
                        setSelectedPlayer({
                          key: `market-${player.selection_key}`,
                          name: player.name,
                          position: player.position,
                          age: player.age,
                          country: player.country,
                          club: player.club_name,
                          skill: player.skill,
                          skills: player.skills,
                          scout_report: player.scout_report,
                          signing_eligibility: player.signing_eligibility,
                          statistics: player.statistics,
                          transfer_history: player.transfer_history,
                          player_history: player.player_history,
                        })
                      }
                    >
                      VIEW PLAYER
                    </button>
                    <button
                      type="button"
                      disabled={
                        economy.finance.embargo ||
                        submittingBid !== null ||
                        !canBidForPlayer(player.age) ||
                        player.signing_eligibility?.eligible === false
                      }
                      title={
                        canBidForPlayer(player.age)
                          ? undefined
                          : "Transfer bids become available when the player turns 18."
                      }
                      onClick={() => void submitBid(player)}
                    >
                      {submittingBid === player.selection_key
                        ? "SUBMITTING…"
                        : canBidForPlayer(player.age)
                          ? "SUBMIT BID"
                          : "UNDER 18 · NO BID"}
                    </button>
                  </div>
                  {bidFeedback[player.selection_key] && (
                    <p className="bid-feedback" aria-live="polite">
                      {bidFeedback[player.selection_key]}
                    </p>
                  )}
                </article>
              );
            })}
          </div>
        </>
      )}
      {section === "free" && (
        <>
          <MarketSpendingPower economy={economy} command={command} />
          <section className="scouting-filters" aria-label="Free-agent filters">
            <label>
              POSITION
              <select
                value={freeAgentPosition}
                onChange={(event) => {
                  setFreeAgentPosition(event.target.value);
                  setFreeAgentPage(1);
                }}
              >
                {freeAgentPositions.map((position) => (
                  <option key={position}>{position}</option>
                ))}
              </select>
            </label>
            <label>
              AGE
              <select
                value={freeAgentAge}
                onChange={(event) => {
                  setFreeAgentAge(event.target.value as ScoutingAgeBand);
                  setFreeAgentPage(1);
                }}
              >
                {scoutingAgeBands.map((age) => (
                  <option key={age}>{age}</option>
                ))}
              </select>
            </label>
            <label>
              ORIGIN
              <select
                value={freeAgentOrigin}
                onChange={(event) => {
                  setFreeAgentOrigin(event.target.value as ScoutingOrigin);
                  setFreeAgentPage(1);
                }}
              >
                {(["All", "Domestic", "Foreign"] as const).map((origin) => (
                  <option key={origin}>{origin}</option>
                ))}
              </select>
            </label>
            <label>
              ABILITY
              <select
                value={freeAgentAbility}
                onChange={(event) => {
                  setFreeAgentAbility(event.target.value);
                  setFreeAgentPage(1);
                }}
              >
                {freeAgentAbilities.map((ability) => (
                  <option key={ability}>{ability}</option>
                ))}
              </select>
            </label>
          </section>
          <div className="market-results-summary" aria-live="polite">
            {freeAgentResults.total === 0
              ? "NO FREE AGENTS MATCH THESE FILTERS"
              : `SHOWING ${freeAgentResults.firstResult}-${freeAgentResults.lastResult} OF ${freeAgentResults.total} FREE AGENTS`}
          </div>
          <div className="market-player-grid">
            {freeAgentResults.items.map((player) => {
              const fit = budgetFit(
                player.weekly_wage_minor_units,
                economy.finance.available_wage_budget_minor_units,
              );
              return (
                <article
                  className="market-player-card"
                  key={player.free_agent_key}
                >
                  <header className="market-player-header">
                    <div>
                      <h3>{player.name}</h3>
                      <small>Free agent</small>
                    </div>
                    {shortlistButton(
                      `free-${player.free_agent_key}`,
                      player.name,
                    )}
                  </header>
                  <div className="market-player-meta">
                    <p>
                      {player.position} · Age {player.age} · {player.country}
                    </p>
                    {player.age < 18 ? (
                      <span className="youth-rating-hidden">SKILLS ONLY</span>
                    ) : (
                      <SkillWord value={player.skill} />
                    )}
                  </div>
                  <SigningEligibilityNotice
                    eligibility={player.signing_eligibility}
                  />
                  <dl className="market-prices">
                    <MarketPrice
                      label="Wage demand"
                      value={`${money(player.weekly_wage_minor_units)}/wk`}
                      fit={fit}
                    />
                    <MarketPrice
                      label="Compensation"
                      value={money(player.compensation_minor_units)}
                    />
                  </dl>
                  <div className="market-player-actions">
                    <button
                      className="market-quiet-action"
                      onClick={() =>
                        setSelectedPlayer({
                          key: `free-${player.free_agent_key}`,
                          name: player.name,
                          position: player.position,
                          age: player.age,
                          country: player.country,
                          club: "Free Agent",
                          skill: player.skill,
                          skills: player.skills,
                          scout_report: player.scout_report,
                          signing_eligibility: player.signing_eligibility,
                          transfer_history: player.transfer_history,
                          player_history: player.player_history,
                        })
                      }
                    >
                      VIEW PLAYER
                    </button>
                    <button
                      disabled={
                        processing ||
                        player.age < 18 ||
                        player.signing_eligibility?.eligible === false
                      }
                      title={
                        player.age < 18
                          ? "Under-18 players can only join through a reserve-squad trial."
                          : undefined
                      }
                      onClick={() =>
                        void command({
                          operation: "negotiate-free-agent",
                          free_agent_key: player.free_agent_key,
                        })
                      }
                    >
                      {player.age < 18
                        ? "YOUTH TRIAL REQUIRED"
                        : pendingCommand?.operation ===
                              "negotiate-free-agent" &&
                            pendingCommand.free_agent_key ===
                              player.free_agent_key
                          ? "OPENING CONTRACT TALKS…"
                          : "OPEN CONTRACT TALKS"}
                    </button>
                  </div>
                </article>
              );
            })}
          </div>
          {freeAgentResults.pageCount > 1 && (
            <nav className="market-pagination" aria-label="Free agents pages">
              <button
                type="button"
                disabled={freeAgentResults.page === 1}
                onClick={() => setFreeAgentPage(freeAgentResults.page - 1)}
              >
                ← PREVIOUS
              </button>
              <span>
                PAGE {freeAgentResults.page} OF {freeAgentResults.pageCount}
              </span>
              <button
                type="button"
                disabled={freeAgentResults.page === freeAgentResults.pageCount}
                onClick={() => setFreeAgentPage(freeAgentResults.page + 1)}
              >
                NEXT →
              </button>
            </nav>
          )}
        </>
      )}
      {section === "negotiations" && (
        <SpendingPower finance={economy.finance} />
      )}
      {section === "negotiations" && (
        <div className="market-grid">
          {economy.finance.pending_bids.filter((bid) =>
            ["contract_pending", "contract_rejected", "completed"].includes(
              bid.status,
            ),
          ).length === 0 &&
            economy.finance.free_agent_negotiations.filter((negotiation) =>
              ["contract_pending", "contract_rejected", "completed"].includes(
                negotiation.status,
              ),
            ).length === 0 && (
              <div className="empty-state">NO CONTRACT TALKS IN PROGRESS</div>
            )}
          {economy.finance.pending_bids
            .filter((bid) =>
              ["contract_pending", "contract_rejected", "completed"].includes(
                bid.status,
              ),
            )
            .map((bid) => {
              const draftKey = `transfer-${bid.player_key}`;
              const pendingOperation =
                pendingCommand?.player_key === bid.player_key
                  ? pendingCommand.operation
                  : null;
              const savingContract =
                pendingOperation === "offer-transfer-contract";
              const wage =
                contractWages[draftKey] ?? bid.minimum_weekly_wage_minor_units;
              const weeklyPayroll =
                economy.finance.wage_budget_minor_units -
                economy.finance.available_wage_budget_minor_units;
              const wageCovenantBreached =
                weeklyPayroll + wage >
                economy.finance.budget_allocation
                  .maximum_wage_budget_minor_units;
              const fee = Math.max(
                signingFees[draftKey] ?? bid.minimum_signing_fee_minor_units,
                bid.minimum_signing_fee_minor_units,
              );
              const agent = Math.max(
                agentFees[draftKey] ?? bid.agent_fee_minor_units,
                bid.agent_fee_minor_units,
              );
              return (
                <article
                  className="negotiation-card"
                  key={`${bid.player_key}-${bid.amount_minor_units}`}
                >
                  <small>{bid.status.replaceAll("_", " ").toUpperCase()}</small>
                  <h3>{bid.player_name}</h3>
                  <p>Transfer fee agreed: {money(bid.amount_minor_units)}</p>
                  <p>
                    Agent fee: {money(bid.agent_fee_minor_units)} · requested
                    term: {bid.requested_years} years
                  </p>
                  <p>
                    Wage demand {money(bid.minimum_weekly_wage_minor_units)}
                    /week · minimum signing-on fee{" "}
                    {money(bid.minimum_signing_fee_minor_units)}
                  </p>
                  {bid.reputation_concern && (
                    <p className="finance-warning">
                      The player has concerns about the club's reputation. His
                      agent hints that a more generous fee might help smooth
                      things over.
                    </p>
                  )}
                  {bid.status === "contract_rejected" && (
                    <p className="finance-warning">
                      {contractOfferResponse(bid.rejection_reason)}
                    </p>
                  )}
                  {bid.status === "contract_rejected" && (
                    <button
                      disabled={processing}
                      onClick={() =>
                        void command({
                          operation: "reopen-transfer-contract",
                          player_key: bid.player_key,
                        })
                      }
                    >
                      {pendingOperation === "reopen-transfer-contract"
                        ? "REOPENING TALKS…"
                        : "REBID CONTRACT"}
                    </button>
                  )}
                  {bid.status === "contract_pending" && (
                    <div className="contract-offer">
                      <dl className="contract-comparison">
                        <div>
                          <dt>PLAYER DEMAND</dt>
                          <dd>
                            {money(bid.minimum_weekly_wage_minor_units)}/wk
                          </dd>
                        </div>
                        <div>
                          <dt>YOUR OFFER</dt>
                          <dd>{money(wage)}/wk</dd>
                        </div>
                        <div>
                          <dt>WAGE ROOM AFTER</dt>
                          <dd>
                            {money(
                              economy.finance
                                .available_wage_budget_minor_units - wage,
                            )}
                            /wk
                          </dd>
                        </div>
                      </dl>
                      <label>
                        WEEKLY WAGE
                        <input
                          type="range"
                          min={wageOfferFloor(
                            bid.minimum_weekly_wage_minor_units,
                          )}
                          max={Math.max(
                            bid.minimum_weekly_wage_minor_units * 6,
                            economy.finance.wage_budget_minor_units,
                          )}
                          step={wageOfferStep(
                            bid.minimum_weekly_wage_minor_units,
                          )}
                          value={wage}
                          onChange={(event) =>
                            setContractWages((current) => ({
                              ...current,
                              [draftKey]: Number(event.target.value),
                            }))
                          }
                        />
                        <output>{money(wage)}/week</output>
                      </label>
                      <label>
                        SIGNING-ON FEE
                        <input
                          type="range"
                          min={bid.minimum_signing_fee_minor_units}
                          max={Math.max(
                            bid.minimum_signing_fee_minor_units * 6,
                            100000000,
                          )}
                          step="100000"
                          value={fee}
                          onChange={(event) =>
                            setSigningFees((current) => ({
                              ...current,
                              [draftKey]: Number(event.target.value),
                            }))
                          }
                        />
                        <output>{money(fee)}</output>
                      </label>
                      <label>
                        AGENT FEE
                        <input
                          type="range"
                          min={bid.agent_fee_minor_units}
                          max={Math.max(
                            bid.agent_fee_minor_units * 6,
                            50000000,
                          )}
                          step="100000"
                          value={agent}
                          onChange={(event) =>
                            setAgentFees((current) => ({
                              ...current,
                              [draftKey]: Number(event.target.value),
                            }))
                          }
                        />
                        <output>{money(agent)}</output>
                      </label>
                      <label>
                        YEARS
                        <select
                          value={contractYears[draftKey] ?? bid.requested_years}
                          onChange={(event) =>
                            setContractYears((current) => ({
                              ...current,
                              [draftKey]: Number(event.target.value),
                            }))
                          }
                        >
                          {[1, 2, 3, 4, 5].map((year) => (
                            <option key={year}>{year}</option>
                          ))}
                        </select>
                      </label>
                      <label>
                        SQUAD ROLE
                        <select
                          value={
                            promisedRoles[`transfer-${bid.player_key}`] ??
                            bid.recommended_promised_role ??
                            "Squad player"
                          }
                          onChange={(event) =>
                            setPromisedRoles((current) => ({
                              ...current,
                              [`transfer-${bid.player_key}`]:
                                event.target.value,
                            }))
                          }
                        >
                          <option>Key player</option>
                          <option>First team</option>
                          <option>Squad player</option>
                          <option>Prospect</option>
                        </select>
                      </label>
                      <p>
                        Up-front total:{" "}
                        {money(bid.amount_minor_units + agent + fee)}
                      </p>
                      {wageCovenantBreached && (
                        <p className="finance-warning" role="alert">
                          CHAIRMAN&apos;S WAGE COVENANT · This contract would
                          take the weekly payroll to{" "}
                          {money(weeklyPayroll + wage)}. The maximum permitted
                          this season is{" "}
                          {money(
                            economy.finance.budget_allocation
                              .maximum_wage_budget_minor_units,
                          )}
                          .
                        </p>
                      )}
                      <button
                        disabled={processing || wageCovenantBreached}
                        aria-busy={savingContract}
                        title={
                          wageCovenantBreached
                            ? "The chairman will not approve a projected payroll above 125% of the season's base wage budget."
                            : undefined
                        }
                        onClick={() =>
                          void command({
                            operation: "offer-transfer-contract",
                            player_key: bid.player_key,
                            weekly_wage_minor_units: wage,
                            signing_fee_minor_units: fee,
                            agent_fee_minor_units: agent,
                            years:
                              contractYears[draftKey] ?? bid.requested_years,
                            promised_role:
                              promisedRoles[`transfer-${bid.player_key}`] ??
                              bid.recommended_promised_role ??
                              "Squad player",
                          })
                        }
                      >
                        {savingContract
                          ? "SAVING CONTRACT OFFER…"
                          : "SUBMIT CONTRACT OFFER"}
                      </button>
                    </div>
                  )}
                  {["contract_pending", "contract_rejected"].includes(
                    bid.status,
                  ) && (
                    <button
                      className="cancel-deal"
                      type="button"
                      disabled={processing}
                      onClick={() =>
                        void command({
                          operation: "cancel-transfer-contract",
                          player_key: bid.player_key,
                        })
                      }
                    >
                      {pendingOperation === "cancel-transfer-contract"
                        ? "CANCELLING DEAL…"
                        : "CANCEL DEAL"}
                    </button>
                  )}
                </article>
              );
            })}
          {economy.finance.free_agent_negotiations
            .filter((negotiation) =>
              ["contract_pending", "contract_rejected", "completed"].includes(
                negotiation.status,
              ),
            )
            .map((negotiation) => {
              const draftKey = `free-${negotiation.free_agent_key}`;
              const pendingOperation =
                pendingCommand?.free_agent_key === negotiation.free_agent_key
                  ? pendingCommand.operation
                  : null;
              const savingContract =
                pendingOperation === "offer-free-agent-contract";
              const wage =
                contractWages[draftKey] ??
                negotiation.minimum_weekly_wage_minor_units;
              const weeklyPayroll =
                economy.finance.wage_budget_minor_units -
                economy.finance.available_wage_budget_minor_units;
              const wageCovenantBreached =
                weeklyPayroll + wage >
                economy.finance.budget_allocation
                  .maximum_wage_budget_minor_units;
              const fee = Math.max(
                signingFees[draftKey] ??
                  negotiation.minimum_signing_fee_minor_units,
                negotiation.minimum_signing_fee_minor_units,
              );
              const agent = Math.max(
                agentFees[draftKey] ?? negotiation.agent_fee_minor_units,
                negotiation.agent_fee_minor_units,
              );
              return (
                <article
                  className="negotiation-card"
                  key={negotiation.free_agent_key}
                >
                  <small>
                    FREE AGENT ·{" "}
                    {negotiation.status.replaceAll("_", " ").toUpperCase()}
                  </small>
                  <h3>{negotiation.player_name}</h3>
                  <p>
                    Agent fee: {money(negotiation.agent_fee_minor_units)} ·
                    requested term: {negotiation.requested_years} years
                  </p>
                  <p>
                    Wage demand{" "}
                    {money(negotiation.minimum_weekly_wage_minor_units)}
                    /week · minimum signing-on fee{" "}
                    {money(negotiation.minimum_signing_fee_minor_units)}
                  </p>
                  {negotiation.reputation_concern && (
                    <p className="finance-warning">
                      The player has concerns about the club&apos;s reputation.
                      His agent hints that a more generous fee might help.
                    </p>
                  )}
                  {negotiation.status === "contract_rejected" && (
                    <>
                      <p className="finance-warning">
                        {contractOfferResponse(negotiation.rejection_reason)}
                      </p>
                      <button
                        disabled={processing}
                        onClick={() =>
                          void command({
                            operation: "reopen-free-agent-contract",
                            free_agent_key: negotiation.free_agent_key,
                          })
                        }
                      >
                        {pendingOperation === "reopen-free-agent-contract"
                          ? "REOPENING TALKS…"
                          : "REBID CONTRACT"}
                      </button>
                    </>
                  )}
                  {negotiation.status === "contract_pending" && (
                    <div className="contract-offer">
                      <dl className="contract-comparison">
                        <div>
                          <dt>PLAYER DEMAND</dt>
                          <dd>
                            {money(negotiation.minimum_weekly_wage_minor_units)}
                            /wk
                          </dd>
                        </div>
                        <div>
                          <dt>YOUR OFFER</dt>
                          <dd>{money(wage)}/wk</dd>
                        </div>
                        <div>
                          <dt>WAGE ROOM AFTER</dt>
                          <dd>
                            {money(
                              economy.finance
                                .available_wage_budget_minor_units - wage,
                            )}
                            /wk
                          </dd>
                        </div>
                      </dl>
                      <label>
                        WEEKLY WAGE
                        <input
                          type="range"
                          min={wageOfferFloor(
                            negotiation.minimum_weekly_wage_minor_units,
                          )}
                          max={Math.max(
                            negotiation.minimum_weekly_wage_minor_units * 6,
                            economy.finance.wage_budget_minor_units,
                          )}
                          step={wageOfferStep(
                            negotiation.minimum_weekly_wage_minor_units,
                          )}
                          value={wage}
                          onChange={(event) =>
                            setContractWages((current) => ({
                              ...current,
                              [draftKey]: Number(event.target.value),
                            }))
                          }
                        />
                        <output>{money(wage)}/week</output>
                      </label>
                      <label>
                        SIGNING-ON FEE
                        <input
                          type="range"
                          min={negotiation.minimum_signing_fee_minor_units}
                          max={Math.max(
                            negotiation.minimum_signing_fee_minor_units * 6,
                            100000000,
                          )}
                          step="100000"
                          value={fee}
                          onChange={(event) =>
                            setSigningFees((current) => ({
                              ...current,
                              [draftKey]: Number(event.target.value),
                            }))
                          }
                        />
                        <output>{money(fee)}</output>
                      </label>
                      <label>
                        AGENT FEE
                        <input
                          type="range"
                          min={negotiation.agent_fee_minor_units}
                          max={Math.max(
                            negotiation.agent_fee_minor_units * 6,
                            50000000,
                          )}
                          step="100000"
                          value={agent}
                          onChange={(event) =>
                            setAgentFees((current) => ({
                              ...current,
                              [draftKey]: Number(event.target.value),
                            }))
                          }
                        />
                        <output>{money(agent)}</output>
                      </label>
                      <label>
                        YEARS
                        <select
                          value={
                            contractYears[draftKey] ??
                            negotiation.requested_years
                          }
                          onChange={(event) =>
                            setContractYears((current) => ({
                              ...current,
                              [draftKey]: Number(event.target.value),
                            }))
                          }
                        >
                          {[1, 2, 3, 4, 5].map((year) => (
                            <option key={year}>{year}</option>
                          ))}
                        </select>
                      </label>
                      <label>
                        SQUAD ROLE
                        <select
                          value={
                            promisedRoles[
                              `free-${negotiation.free_agent_key}`
                            ] ??
                            negotiation.recommended_promised_role ??
                            "Squad player"
                          }
                          onChange={(event) =>
                            setPromisedRoles((current) => ({
                              ...current,
                              [`free-${negotiation.free_agent_key}`]:
                                event.target.value,
                            }))
                          }
                        >
                          <option>Key player</option>
                          <option>First team</option>
                          <option>Squad player</option>
                          <option>Prospect</option>
                        </select>
                      </label>
                      <p>
                        Up-front total:{" "}
                        {money(
                          negotiation.compensation_minor_units + agent + fee,
                        )}
                      </p>
                      {wageCovenantBreached && (
                        <p className="finance-warning" role="alert">
                          CHAIRMAN&apos;S WAGE COVENANT · This contract would
                          take the weekly payroll to{" "}
                          {money(weeklyPayroll + wage)}. The maximum permitted
                          this season is{" "}
                          {money(
                            economy.finance.budget_allocation
                              .maximum_wage_budget_minor_units,
                          )}
                          .
                        </p>
                      )}
                      <button
                        disabled={processing || wageCovenantBreached}
                        aria-busy={savingContract}
                        title={
                          wageCovenantBreached
                            ? "The chairman will not approve a projected payroll above 125% of the season's base wage budget."
                            : undefined
                        }
                        onClick={() =>
                          void command({
                            operation: "offer-free-agent-contract",
                            free_agent_key: negotiation.free_agent_key,
                            weekly_wage_minor_units: wage,
                            signing_fee_minor_units: fee,
                            agent_fee_minor_units: agent,
                            years:
                              contractYears[draftKey] ??
                              negotiation.requested_years,
                            promised_role:
                              promisedRoles[
                                `free-${negotiation.free_agent_key}`
                              ] ??
                              negotiation.recommended_promised_role ??
                              "Squad player",
                          })
                        }
                      >
                        {savingContract
                          ? "SAVING CONTRACT OFFER…"
                          : "SUBMIT CONTRACT OFFER"}
                      </button>
                    </div>
                  )}
                  {["contract_pending", "contract_rejected"].includes(
                    negotiation.status,
                  ) && (
                    <button
                      className="cancel-deal"
                      type="button"
                      disabled={processing}
                      onClick={() =>
                        void command({
                          operation: "cancel-free-agent-contract",
                          free_agent_key: negotiation.free_agent_key,
                        })
                      }
                    >
                      {pendingOperation === "cancel-free-agent-contract"
                        ? "CANCELLING DEAL…"
                        : "CANCEL DEAL"}
                    </button>
                  )}
                </article>
              );
            })}
        </div>
      )}
      {section === "contracts" && (
        <div>
          {economy.finance.last_contract_outcome?.status === "agreed" &&
            typeof economy.finance.last_contract_outcome
              .agreed_weekly_wage_minor_units === "number" &&
            typeof economy.finance.last_contract_outcome
              .agreed_contract_years === "number" &&
            typeof economy.finance.last_contract_outcome
              .agreed_contract_games === "number" && (
              <aside className="contract-confirmation" role="status">
                <small>LAST CONTRACT AGREED</small>
                <strong>
                  {economy.finance.last_contract_outcome.player_name} ·{" "}
                  {money(
                    economy.finance.last_contract_outcome
                      .agreed_weekly_wage_minor_units,
                  )}
                  /wk
                </strong>
                <span>
                  {economy.finance.last_contract_outcome.agreed_contract_years}{" "}
                  year
                  {economy.finance.last_contract_outcome
                    .agreed_contract_years === 1
                    ? ""
                    : "s"}{" "}
                  ·{" "}
                  {economy.finance.last_contract_outcome.agreed_contract_games}{" "}
                  games
                </span>
              </aside>
            )}
          {listingWithdrawalLocked && (
            <p className="finance-warning" role="alert">
              CHAIRMAN&apos;S TRANSFER LIST · Players cannot be withdrawn until
              the club is back within its overdraft limit.
            </p>
          )}
          {expiredContractPlayers.length > 0 && (
            <p className="finance-warning" role="alert">
              CONTRACT ACTION REQUIRED · {expiredContractNames}{" "}
              {expiredContractPlayers.length === 1 ? "is" : "are"} out of
              contract. Offer new terms or release{" "}
              {expiredContractPlayers.length === 1 ? "this player" : "them"}{" "}
              before continuing.
            </p>
          )}
          <div className="semantic-table">
            <table>
              <thead>
                <tr>
                  <th>Player</th>
                  <th>Pos</th>
                  <th>Rating</th>
                  <th>Age</th>
                  <th>Country</th>
                  <th>Value</th>
                  <th>Role</th>
                  <th>Expires</th>
                  <th>Wage</th>
                  <th>Action</th>
                </tr>
              </thead>
              <tbody>
                {orderSquad(economy.squad_contracts).map((player) => (
                  <tr
                    className={
                      player.renewal.expired
                        ? "contract-expired-row"
                        : undefined
                    }
                    key={player.selection_key}
                  >
                    <th>{player.name}</th>
                    <td>{positionShorthand(player.position)}</td>
                    <td>
                      {player.age < 18 ? (
                        <span className="youth-rating-hidden">SKILLS ONLY</span>
                      ) : (
                        <SkillWord value={player.skill} />
                      )}
                    </td>
                    <td>{player.age}</td>
                    <td>{player.country}</td>
                    <td>
                      {displayedPlayerValuation(
                        player.age,
                        money(player.valuation_minor_units),
                      )}
                    </td>
                    <td>{player.contract.promised_role}</td>
                    <td>
                      {player.retiring_this_season
                        ? "Retiring at end of season"
                        : player.renewal.expired
                          ? "EXPIRED"
                          : `${player.contract.games_remaining} games`}
                    </td>
                    <td>{money(player.contract.weekly_wage_minor_units)}</td>
                    <td>
                      {player.age >= 18 && (
                        <>
                          <button
                            onClick={() => {
                              setAmount(
                                player.renewal.minimum_weekly_wage_minor_units,
                              );
                              setRenewalYears(3);
                              setRenewalOutcome(null);
                              setRenewalPlayer(player);
                            }}
                          >
                            {player.renewal.expired
                              ? "RENEW NOW"
                              : "OFFER CONTRACT"}
                          </button>
                          <button
                            disabled={player.listed && listingWithdrawalLocked}
                            onClick={() =>
                              void command({
                                operation: player.listed
                                  ? "withdraw-listing"
                                  : "list-player",
                                player_key: player.selection_key,
                              })
                            }
                          >
                            {player.listed && listingWithdrawalLocked
                              ? "LOCKED"
                              : player.listed
                                ? "WITHDRAW"
                                : "LIST"}
                          </button>
                        </>
                      )}
                      <button
                        className="danger-button"
                        onClick={() => setReleasePlayer(player)}
                      >
                        RELEASE
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}
      {section === "offers" && (
        <section>
          <h3>
            Weekly transfer inbox · {economy.incoming_offers.length} offers
          </h3>
          <p>
            Review your bids together. Keeping an offer open does not approve a
            sale. Return to Offers whenever you want to decide.
          </p>
          <button disabled={!reviewOffers || reviewBusy} onClick={reviewOffers}>{reviewBusy ? "Saving offer review…" : reviewOffers ? "Keep offers open & return to office" : "OFFER REVIEW UNAVAILABLE"}</button>
          <p>{reviewOffers ? "Keep every offer pending and save that you reviewed this inbox. No sale or rejection is made." : "Transfer inbox review is unavailable for this saved stage. No offer has been accepted or reviewed."}</p>
          <div className="market-grid">
            {economy.incoming_offers.map((offer) => (
              <article key={offer.offer_key}>
                <small>{offer.status.toUpperCase()}{offer.reviewed === true ? " · REVIEWED" : offer.status === "pending" ? " · NOT REVIEWED" : ""}</small>
                <h3>{offer.club_name}</h3>
                <h4>{offer.player_name}</h4>
                {offer.interest_reason && (
                  <p className="offer-player-meta">
                    {offer.interest_reason === "opponent-performance"
                      ? "IMPRESSED AFTER FACING HIM"
                      : offer.interest_reason === "scouted-target"
                        ? "PRIORITY SCOUTING TARGET"
                        : "TRANSFER-LISTED PLAYER"}
                  </p>
                )}
                <div className="incoming-offer-values">
                  <span>
                    PLAYER VALUE
                    <strong>
                      {displayedPlayerValuation(
                        offer.player_age,
                        money(offer.valuation_minor_units),
                      )}
                    </strong>
                  </span>
                  <span>
                    OFFER VALUE
                    <strong>{money(offer.amount_minor_units)}</strong>
                  </span>
                </div>
                <p className="offer-player-meta">
                  {positionShorthand(offer.player_position)} · Age{" "}
                  {offer.player_age} · {offer.contract_games_remaining} games
                  remaining
                </p>
                <p className="offer-player-meta">
                  RATING ·{" "}
                  {offer.player_age < 18 ? (
                    <span className="youth-rating-hidden">SKILLS ONLY</span>
                  ) : (
                    <SkillWord value={offer.player_skill} />
                  )}{" "}
                  · CURRENT WAGE{" "}
                  <strong>{money(offer.weekly_wage_minor_units)}/wk</strong>
                </p>
                <button
                  className="secondary-action"
                  disabled={!squadPlayersByKey.has(offer.selection_key)}
                  onClick={() => {
                    const player = squadPlayersByKey.get(offer.selection_key);
                    if (!player) return;
                    setSelectedPlayer({
                      key: `offer-${offer.offer_key}`,
                      name: player.name,
                      position: player.position,
                      age: player.age,
                      country: player.country,
                      club: player.club_name,
                      skill: player.skill,
                      skills: player.skills,
                      scout_report: player.scout_report,
                      signing_eligibility: player.signing_eligibility,
                      statistics: player.statistics,
                      transfer_history: player.transfer_history,
                      player_history: player.player_history,
                    });
                  }}
                >
                  VIEW PLAYER
                </button>
                <p
                  className={`offer-player-meta ${
                    economy.finance.available_wage_budget_minor_units < 0
                      ? "finance-warning"
                      : ""
                  }`}
                >
                  WAGE BUDGET AVAILABLE ·{" "}
                  <strong>
                    {money(economy.finance.available_wage_budget_minor_units)}
                    /wk
                  </strong>
                </p>
                {offer.status === "pending" && (
                  <p>
                    {resolvedOfferKeys.has(offer.offer_key) && (
                      <strong>OFFER ALREADY RESOLVED</strong>
                    )}
                    {respondingOfferKeys.has(offer.offer_key) && (
                      <strong>RESPONDING…</strong>
                    )}
                    <button
                      disabled={
                        respondingOfferKeys.has(offer.offer_key) ||
                        resolvedOfferKeys.has(offer.offer_key)
                      }
                      onClick={() =>
                        void respondToOffer(offer.offer_key, "accept-offer")
                      }
                    >
                      ACCEPT
                    </button>
                    <button
                      disabled={
                        respondingOfferKeys.has(offer.offer_key) ||
                        resolvedOfferKeys.has(offer.offer_key)
                      }
                      onClick={() =>
                        void respondToOffer(offer.offer_key, "reject-offer")
                      }
                    >
                      REJECT
                    </button>
                  </p>
                )}
              </article>
            ))}
          </div>
        </section>
      )}
    </>
  );
}

function Finance({
  economy,
  command,
}: {
  economy: Economy;
  command: (
    command: Record<string, unknown>,
    onError?: (message: string) => void,
  ) => Promise<Economy | null>;
}) {
  const finance = economy.finance;
  const [allocationDirection, setAllocationDirection] = useState<
    "transfer-to-wage" | "wage-to-transfer"
  >("transfer-to-wage");
  const [weeklyAllocation, setWeeklyAllocation] = useState("");
  const [allocationError, setAllocationError] = useState("");
  const actualWages =
    finance.budget_review?.weekly_payroll_minor_units ??
    finance.wage_budget_minor_units - finance.available_wage_budget_minor_units;
  const wageWarning =
    finance.available_wage_budget_minor_units < 0
      ? (finance.budget_review?.warning ??
        "The chairman has ordered the wage bill to be brought back within budget.")
      : null;
  const allocation = finance.budget_allocation;
  const weeklyAllocationMinor = Math.round(
    Math.max(0, Number(weeklyAllocation) || 0) * 100,
  );
  const maximumWeeklyAllocation =
    allocationDirection === "transfer-to-wage"
      ? allocation.max_transfer_to_wage_weekly_minor_units
      : allocation.max_wage_to_transfer_weekly_minor_units;
  const transferImpact = weeklyAllocationMinor * allocation.weeks_remaining;
  const allocationValid =
    weeklyAllocationMinor > 0 &&
    weeklyAllocationMinor <= maximumWeeklyAllocation;

  async function submitAllocation(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setAllocationError("");
    const updated = await command(
      {
        operation: "allocate-budget",
        allocation_direction: allocationDirection,
        weekly_wage_minor_units: weeklyAllocationMinor,
      },
      setAllocationError,
    );
    if (updated) setWeeklyAllocation("");
  }

  return (
    <>
      <WindowTitle number="08" title="Club finance & cash flow" />
      {finance.embargo && (
        <p className="finance-warning">
          TRANSFER EMBARGO ·{" "}
          {finance.overdraft_review?.warning ?? "OVERDRAFT LIMIT BREACHED"}
        </p>
      )}
      {wageWarning && (
        <p className="finance-warning">
          CHAIRMAN&apos;S WARNING · {wageWarning}
        </p>
      )}
      <SpendingPower finance={finance} />
      <div className="finance-cards">
        <article>
          <small>WAGE BUDGET</small>
          <strong>{money(finance.wage_budget_minor_units)}/wk</strong>
        </article>
        <article>
          <small>ACTUAL WAGE SPEND</small>
          <strong>{money(actualWages)}/wk</strong>
        </article>
        <article>
          <small>
            {finance.available_wage_budget_minor_units >= 0
              ? "UNDER WAGE BUDGET"
              : "OVER WAGE BUDGET"}
          </small>
          <strong>
            {money(Math.abs(finance.available_wage_budget_minor_units))}/wk
          </strong>
        </article>
        <article>
          <small>OVERDRAFT LIMIT</small>
          <strong>{money(finance.overdraft_limit_minor_units)}</strong>
        </article>
      </div>
      <form
        className="budget-allocation-panel"
        onSubmit={(event) => void submitAllocation(event)}
      >
        <div>
          <small>BUDGET ALLOCATION</small>
          <h3>Move funds between transfer and wage budgets</h3>
          <p>
            The conversion covers the remaining {allocation.weeks_remaining}{" "}
            weeks of this season. Your wage budget can never be reduced below
            the current payroll of{" "}
            {money(allocation.weekly_payroll_minor_units)}
            /week, or increased above 125% of its seasonal base. This
            season&apos;s base is{" "}
            {money(allocation.base_wage_budget_minor_units)}/week and the
            maximum is {money(allocation.maximum_wage_budget_minor_units)}/week.
          </p>
        </div>
        <label>
          DIRECTION
          <select
            value={allocationDirection}
            onChange={(event) => {
              setAllocationDirection(
                event.target.value as "transfer-to-wage" | "wage-to-transfer",
              );
              setWeeklyAllocation("");
              setAllocationError("");
            }}
          >
            <option value="transfer-to-wage">
              Transfer budget → wage budget
            </option>
            <option value="wage-to-transfer">
              Wage budget → transfer budget
            </option>
          </select>
        </label>
        <label>
          WEEKLY WAGE-BUDGET CHANGE (£)
          <input
            inputMode="decimal"
            min="1"
            max={(maximumWeeklyAllocation / 100).toFixed(2)}
            step="0.01"
            type="number"
            value={weeklyAllocation}
            onChange={(event) => {
              setWeeklyAllocation(event.target.value);
              setAllocationError("");
            }}
          />
        </label>
        <div className="budget-allocation-impact" aria-live="polite">
          <span>
            MAXIMUM CHANGE
            <strong>{money(maximumWeeklyAllocation)}/week</strong>
          </span>
          <span>
            TRANSFER-BUDGET IMPACT
            <strong>
              {allocationDirection === "transfer-to-wage" ? "−" : "+"}
              {budgetMoney(transferImpact)}
            </strong>
          </span>
        </div>
        {allocationError && (
          <p className="finance-warning" role="alert">
            {allocationError}
          </p>
        )}
        <button disabled={!allocationValid} type="submit">
          {allocationDirection === "transfer-to-wage"
            ? "INCREASE WAGE BUDGET"
            : "INCREASE TRANSFER BUDGET"}
        </button>
      </form>
      <p>
        Accounts periods count weekly account updates across your career, not
        calendar weeks within a season.
      </p>
      {finance.computer_transfers?.length > 0 && (
        <details>
          <summary>The latest transfer updates</summary>
          <ComputerTransferRoundup transfers={finance.computer_transfers} />
        </details>
      )}
      <div className="semantic-table">
        <table>
          <caption>Club accounts · income and expenditure</caption>
          <thead>
            <tr>
              <th>Accounts period</th>
              <th>Transaction</th>
              <th>Details</th>
              <th>In / Out</th>
              <th>Running balance</th>
            </tr>
          </thead>
          <tbody>
            {[...finance.ledger].reverse().map((entry, index) => (
              <tr key={`${entry.tick}-${entry.category}-${index}`}>
                <td>{entry.tick === 0 ? "OPENING" : entry.tick}</td>
                <td>{clubLedgerCategoryLabel(entry.category)}</td>
                <td>{entry.description}</td>
                <td
                  className={
                    entry.amount_minor_units >= 0
                      ? "club-accounts-income"
                      : "club-accounts-outgoing"
                  }
                >
                  {money(entry.amount_minor_units)}
                </td>
                <td>{money(entry.balance_minor_units)}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </>
  );
}

function BoardAssessmentDetails({
  assessment,
}: {
  assessment: BoardAssessment;
}) {
  return (
    <section className="board-assessment" aria-label="Board decision evidence">
      <h4>{assessment.decision}</h4>
      <p>{assessment.explanation}</p>
      <dl className="contract-comparison">
        <div>
          <dt>OBJECTIVE AT REVIEW</dt>
          <dd>{assessment.objective}</dd>
        </div>
        <div>
          <dt>LEAGUE POSITION</dt>
          <dd>{ordinal(assessment.league_position)}</dd>
        </div>
        <div>
          <dt>RECENT LEAGUE POINTS · UP TO FIVE MATCHES</dt>
          <dd>{assessment.recent_points}</dd>
        </div>
        <div>
          <dt>SUPPORT CHANGE</dt>
          <dd>
            {assessment.confidence_change > 0 ? "+" : ""}
            {assessment.confidence_change}
          </dd>
        </div>
      </dl>
      {assessment.match_reason && (
        <p>Latest match: {assessment.match_reason}</p>
      )}
      {assessment.review_week !== undefined && (
        <p>
          Review date: Season {assessment.review_season}, Week{" "}
          {assessment.review_week}.
        </p>
      )}
      <small>
        Recorded in Season {assessment.season}, Week {assessment.week}.
      </small>
    </section>
  );
}

function DevelopmentPlanner({
  development,
  command,
  processing,
}: {
  development: NonNullable<LivingCareer["development"]>;
  command: (command: Record<string, unknown>) => Promise<void>;
  processing: boolean;
}) {
  const [playerKey, setPlayerKey] = useState(
    development.candidates[0]?.player_key ?? -1,
  );
  const [role, setRole] = useState(
    development.candidates[0]?.position ?? "Centre midfield",
  );
  const [minutes, setMinutes] = useState(900);
  return (
    <article className="window development-planner">
      <h2>Prospect development plans</h2>
      <p>
        Choose a role focus and competitive-minutes target for a player aged 23
        or younger. Progress reviews arrive after every four competitive club
        matches. This guides selection; it does not grant a skill bonus or
        change a player's natural position.
      </p>
      {development.candidates.length > 0 && (
        <form
          className="filter-bar"
          onSubmit={(event) => {
            event.preventDefault();
            void command({
              operation: "set-development-plan",
              player_key: playerKey,
              position: role,
              minutes_goal: minutes,
            });
          }}
        >
          <label>
            PROSPECT
            <select
              value={playerKey}
              onChange={(event) => {
                const key = Number(event.target.value);
                setPlayerKey(key);
                const plan = development.plans.find(
                  (plan) => plan.player_key === key && !plan.completed,
                );
                setRole(
                  plan?.role ??
                    development.candidates.find(
                      (player) => player.player_key === key,
                    )?.position ??
                    "Centre midfield",
                );
                setMinutes(plan?.minutes_goal ?? 900);
              }}
            >
              {development.candidates.map((player) => (
                <option key={player.player_key} value={player.player_key}>
                  {player.name} · {player.position}
                </option>
              ))}
            </select>
          </label>
          <label>
            ROLE FOCUS
            <select
              value={role}
              onChange={(event) => setRole(event.target.value)}
            >
              {development.role_options
                .filter(
                  (option) =>
                    (option === "Goalkeeper") ===
                    (development.candidates.find(
                      (player) => player.player_key === playerKey,
                    )?.position ===
                      "Goalkeeper"),
                )
                .map((option) => (
                  <option key={option}>{option}</option>
                ))}
            </select>
          </label>
          <label>
            COMPETITIVE MINUTES TARGET
            <input
              type="number"
              min={90}
              max={6000}
              step={90}
              value={minutes}
              onChange={(event) => setMinutes(Number(event.target.value))}
              required
            />
          </label>
          <button disabled={processing}>SAVE DEVELOPMENT PLAN</button>
        </form>
      )}
      {development.candidates.length === 0 && (
        <p>No eligible young players at this club.</p>
      )}
      <div className="market-grid">
        {development.plans.map((plan) => (
          <article key={plan.player_key}>
            <small>
              SEASON {plan.season} ·{" "}
              {plan.completed
                ? "COMPLETED SEASON"
                : plan.target_met
                  ? "TARGET MET"
                  : "IN PROGRESS"}
            </small>
            <h3>
              {plan.name} · {plan.role}
            </h3>
            <p>
              {plan.minutes} / {plan.minutes_goal} competitive minutes since the
              plan began.
            </p>
            <progress
              aria-label={`${plan.name} development minutes`}
              max={plan.minutes_goal}
              value={Math.min(plan.minutes, plan.minutes_goal)}
            />
            <p>{plan.feedback}</p>
            {plan.current_skill && (
              <p>
                Skill assessment: {plan.baseline_skill} → {plan.current_skill}.
              </p>
            )}
          </article>
        ))}
      </div>
    </article>
  );
}

function LivingCareerScreen({
  players,
  applyRecoveryPlan,
  living,
  command,
  section,
  setSection,
  attention,
  processing,
  clearAttention,
  openSeasonSquad,
  viewClub,
}: {
  players: Player[];
  applyRecoveryPlan: (plan: RecoveryPlan) => boolean;
  living: LivingCareer;
  command: (command: Record<string, unknown>) => Promise<void>;
  section: LivingSection;
  setSection: (section: LivingSection) => void;
  attention: "approach" | null;
  processing: boolean;
  clearAttention: () => void;
  openSeasonSquad: (season: ManagerSeason) => void;
  viewClub: (club: string) => void;
}) {
  const [capacity, setCapacity] = useState(living.stadium.capacity + 5000);
  const [addingTrialist, setAddingTrialist] = useState(false);
  const approachRef = useRef<HTMLElement | null>(null);
  useEffect(() => {
    if (section !== "manager" || attention === null) return;
    const target = approachRef.current;
    if (!target) return;
    target.scrollIntoView({ behavior: "smooth", block: "center" });
    target.focus({ preventScroll: true });
    clearAttention();
  }, [attention, clearAttention, section]);
  return (
    <>
      <WindowTitle number="09" title="Living career" />
      <div className="filter-bar">
        {(["board", "youth", "manager", "transfers", "stadium"] as const).map(
          (item) => (
            <button
              key={item}
              aria-pressed={section === item}
              onClick={() => setSection(item)}
            >
              {item.toUpperCase()}
            </button>
          ),
        )}
      </div>
      {section === "board" && (
        <div className="living-grid">
          <article>
            <small>BOARD SUPPORT</small>
            <strong className="big-stat board-support-label">
              {boardSupportLabel(living.board.confidence)}
            </strong>
            <div
              className="confidence-meter"
              role="progressbar"
              aria-label={`Board support: ${boardSupportLabel(living.board.confidence)}`}
              aria-valuemin={0}
              aria-valuemax={100}
              aria-valuenow={living.board.confidence}
            >
              <i style={{ width: `${living.board.confidence}%` }} />
            </div>
          </article>
          <article>
            <small>CURRENT OBJECTIVE</small>
            <h3>{living.board.objective}</h3>
            {living.board.warning && <p>{living.board.warning}</p>}
            {living.board.assessment && (
              <BoardAssessmentDetails assessment={living.board.assessment} />
            )}
          </article>
          <article className="chairman-profile-card">
            <small>CHAIRMAN</small>
            <h3>{living.board.chairman.name}</h3>
            <p>
              {living.board.chairman.wealth} · {living.board.chairman.attitude}
            </p>
            <div className="chairman-traits">
              <ChairmanTraitMeter
                description={living.board.chairman.attitude}
                label="Temperament"
                leftLabel="Impatient"
                rightLabel="Patient"
                value={living.board.chairman.patience}
              />
              <ChairmanTraitMeter
                description={chairmanTraitDescription(
                  living.board.chairman.youth_focus,
                )}
                label="Youth focus"
                value={living.board.chairman.youth_focus}
              />
              <ChairmanTraitMeter
                description={chairmanTraitDescription(
                  living.board.chairman.ambition,
                )}
                label="Ambition"
                value={living.board.chairman.ambition}
              />
            </div>
          </article>
          <article className="club-expectations-card">
            <small>CLUB EXPECTATIONS</small>
            <div className="club-expectations-list">
              {(living.board.expectations ?? []).map((expectation) => (
                <section key={expectation.category}>
                  <span
                    className={`expectation-status expectation-status-${expectation.status}`}
                  >
                    {expectation.status.replace("-", " ")}
                  </span>
                  <h3>{expectation.label}</h3>
                  <p>{expectation.detail}</p>
                </section>
              ))}
            </div>
          </article>
        </div>
      )}
      {section === "youth" && (
        <>
          {living.development && (
            <DevelopmentPlanner
              key={`${living.manager.club_name}-${living.season}`}
              development={living.development}
              command={command}
              processing={processing}
            />
          )}
          <div className="youth-trialist-header">
            <p className="youth-capacity">
              YOUTH PLACES · {living.youth.under_18_count}/
              {living.youth.under_18_limit} &nbsp; TRIALISTS ·{" "}
              {living.youth.trialists.length}/{living.youth.trialist_limit}
            </p>
            <button
              disabled={
                processing ||
                living.youth.trialists.length >= living.youth.trialist_limit
              }
              onClick={() => setAddingTrialist(true)}
            >
              {living.youth.trialists.length >= living.youth.trialist_limit
                ? "TRIALIST LIMIT REACHED"
                : "ADD TRIALIST"}
            </button>
          </div>
          <TrialistRoster
            command={command}
            processing={processing}
            showReviewActions
            trialists={living.youth.trialists}
            youthAtCapacity={
              living.youth.under_18_count >= living.youth.under_18_limit
            }
          />
          {addingTrialist && (
            <AddTrialistDialog
              close={() => setAddingTrialist(false)}
              command={command}
              processing={processing}
            />
          )}
        </>
      )}
      {section === "manager" && (
        <div className="living-grid">
          <article>
            <small>MANAGER STATUS</small>
            <h3>{living.manager.status.toUpperCase()}</h3>
            <p>{living.manager.club_name ?? "Awaiting an appointment"}</p>
          </article>
          <article>
            <small>LIFETIME RECORD</small>
            <p>
              {living.manager.seasons} seasons · {living.manager.matches}{" "}
              matches · {living.manager.wins} wins · {living.manager.trophies}{" "}
              trophies
            </p>
          </article>
          <article className="living-wide">
            <small>REPUTATION</small>
            <div className="reputation-row">
              {Object.entries(living.manager.reputation).map(
                ([name, value]) => (
                  <span key={name}>
                    {name} <strong>{value}</strong>
                  </span>
                ),
              )}
            </div>
          </article>
          {living.manager.status === "employed" &&
            living.board.appointment_context?.season === living.season && (
              <>
                <article className="living-wide">
                  <h3>THE INHERITED POSITION</h3>
                  <p>{living.board.appointment_context.detail}</p>
                </article>
                <RecoveryAssistantBriefing
                  players={players}
                  objective={living.board.objective}
                  apply={applyRecoveryPlan}
                  processing={processing}
                />
              </>
            )}
          <CompletedSeasonHistory
            title="Manager season history"
            history={completedSeasonEntries(
              living.manager.history,
              living.season,
            )}
            openSeasonSquad={openSeasonSquad}
          />
          {living.job_search.last_outcome && (
            <article className="living-wide">
              <small>JOB NEWS</small>
              <h3>{living.job_search.last_outcome}</h3>
            </article>
          )}
          {living.manager.last_dismissal && (
            <article className="living-wide">
              <small>LAST DISMISSAL · RECORDED BOARD DECISION</small>
              <h3>{living.manager.last_dismissal.club_name}</h3>
              <p>{living.manager.last_dismissal.reason}</p>
              {living.manager.last_dismissal.assessment && (
                <BoardAssessmentDetails
                  assessment={living.manager.last_dismissal.assessment}
                />
              )}
              <p>
                Season {living.manager.last_dismissal.season}, week{" "}
                {living.manager.last_dismissal.week}
              </p>
            </article>
          )}
          {living.manager.status === "employed" && (
            <article className="living-wide">
              <h3>JOB INBOX</h3>
              <label>
                <input
                  type="checkbox"
                  checked={living.job_search.considering_moves !== false}
                  disabled={processing}
                  onChange={(event) =>
                    void command({
                      operation: "set-job-interest",
                      considering_moves: event.target.checked,
                    })
                  }
                />{" "}
                Considering moves this season
              </label>
              <p>
                Switch off to stop new unsolicited approaches for the rest of
                this season. Existing messages remain available. This resets
                next season and never prevents recovery jobs if you become
                unemployed.
              </p>
            </article>
          )}
          {living.job_search.approaches
            .filter((approach) => approach.status === "pending")
            .map((approach, index) => (
              <article
                className="living-wide"
                key={approach.club_name}
                ref={index === 0 ? approachRef : undefined}
                tabIndex={-1}
              >
                <small>
                  UNSOLICITED APPROACH · {approach.division}
                  {approach.club_reputation
                    ? ` · ${approach.club_reputation} club reputation`
                    : ""}
                </small>
                <h3>{approach.club_name}</h3>
                <p>{approach.objective}</p>
                <p>
                  WHY YOU FIT · The board value your strongest reputation area,{" "}
                  <strong>
                    {strongestReputationArea(living.manager.reputation)}
                  </strong>
                  , and believe it suits this objective.
                </p>
                <button
                  className="secondary"
                  onClick={() => viewClub(approach.club_name)}
                >
                  VIEW CLUB
                </button>
                <button
                  onClick={() =>
                    void command({
                      operation: "respond-approach",
                      approach_id: approach.approach_id,
                      approach_club_name: approach.club_name,
                      accept: true,
                    })
                  }
                >
                  ACCEPT APPROACH
                </button>
                <button
                  className="secondary"
                  onClick={() =>
                    void command({
                      operation: "respond-approach",
                      approach_id: approach.approach_id,
                      approach_club_name: approach.club_name,
                      accept: false,
                    })
                  }
                >
                  DECLINE
                </button>
              </article>
            ))}
          {living.manager.status === "unemployed" && (
            <AvailableJobs
              living={living}
              viewClub={viewClub}
              applyForJob={(club) =>
                void command({ operation: "apply-job", club_name: club })
              }
            />
          )}
          {living.manager_pressure.length > 0 && (
            <div className="semantic-table living-wide manager-pressure-table">
              <table>
                <caption>Managers under pressure</caption>
                <thead>
                  <tr>
                    <th>Risk</th>
                    <th>Manager</th>
                    <th>Club</th>
                    <th>Division</th>
                    <th>Position</th>
                    <th>Expected</th>
                    <th>Lost in row</th>
                  </tr>
                </thead>
                <tbody>
                  {living.manager_pressure.map((manager, index) => (
                    <tr key={`${manager.name}-${manager.club_name}`}>
                      <td>
                        <span
                          className={`manager-pressure manager-pressure-${manager.pressure.toLowerCase()}`}
                        >
                          {index + 1} · {manager.pressure}
                        </span>
                      </td>
                      <th>{manager.name}</th>
                      <td>{manager.club_name}</td>
                      <td>{manager.division}</td>
                      <td>{manager.position}</td>
                      <td>{manager.expected_position}</td>
                      <td>{manager.losing_streak}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
          {living.unemployed_managers.length > 0 && (
            <div className="semantic-table living-wide">
              <table>
                <caption>Available managers</caption>
                <thead>
                  <tr>
                    <th>Manager</th>
                    <th>Ability</th>
                    <th>Reputation</th>
                    <th>Last club</th>
                  </tr>
                </thead>
                <tbody>
                  {living.unemployed_managers.map((manager) => (
                    <tr key={manager.manager_id}>
                      <th>{manager.name}</th>
                      <td>{manager.ability}</td>
                      <td>{manager.reputation}</td>
                      <td>{manager.previous_club_name ?? "Unattached"}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </div>
      )}
      {section === "transfers" && (
        <TransferHistoryTable
          history={living.manager.transfer_history}
          showPlayer
        />
      )}
      {section === "stadium" && (
        <div className="living-grid">
          <article>
            <small>CURRENT CAPACITY</small>
            <strong className="big-stat">
              {living.stadium.capacity.toLocaleString()}
            </strong>
            <p>
              {living.stadium.infrastructure_reputation} infrastructure
              reputation
            </p>
          </article>
          <article>
            <small>EXPANSION REQUEST</small>
            <label>
              TARGET CAPACITY
              <input
                type="number"
                min={living.stadium.capacity + 1}
                max={living.stadium.capacity + 20000}
                value={capacity}
                onChange={(event) => setCapacity(Number(event.target.value))}
              />
            </label>
            <button
              disabled={living.stadium.project !== null}
              onClick={() =>
                void command({ operation: "request-stadium", capacity })
              }
            >
              REQUEST PROJECT
            </button>
          </article>
          {living.stadium.project && (
            <article className="living-wide">
              <small>CONSTRUCTION IN PROGRESS</small>
              <h3>
                {living.stadium.project.target_capacity.toLocaleString()} seats
              </h3>
              <p>
                {living.stadium.project.home_matches_remaining} home matches
                remaining
              </p>
              <p>
                Committed cost {money(living.stadium.project.cost_minor_units)}
              </p>
            </article>
          )}
        </div>
      )}
    </>
  );
}

function chairmanTraitDescription(value: number) {
  if (value >= 85) return "Very high";
  if (value >= 70) return "High";
  if (value >= 50) return "Measured";
  if (value >= 35) return "Low";
  return "Very low";
}

function chairmanTraitTone(value: number) {
  if (value >= 70) return "high";
  if (value >= 40) return "medium";
  return "low";
}

function ChairmanTraitMeter({
  label,
  description,
  value,
  leftLabel = "Low",
  rightLabel = "High",
}: {
  label: string;
  description: string;
  value: number;
  leftLabel?: string;
  rightLabel?: string;
}) {
  const clamped = Math.max(0, Math.min(100, value));
  const filled = Math.round(clamped / 10);

  return (
    <div className="chairman-trait">
      <div>
        <span>{label}</span>
        <strong
          className={`chairman-trait-value-${chairmanTraitTone(clamped)}`}
        >
          {description}
        </strong>
      </div>
      <span
        aria-label={`${label}: ${description}`}
        aria-valuemax={100}
        aria-valuemin={0}
        aria-valuenow={clamped}
        className="skill-segments chairman-trait-segments"
        role="progressbar"
      >
        {Array.from({ length: 10 }, (_, index) => (
          <i
            aria-hidden="true"
            className={index < filled ? "filled" : ""}
            key={index}
          />
        ))}
      </span>
      <span className="chairman-trait-axis" aria-hidden="true">
        <span>{leftLabel}</span>
        <span>{rightLabel}</span>
      </span>
    </div>
  );
}
