import type {
  Football,
  Economy,
  LivingCareer,
  MatchReport,
  Credits,
} from "../game/PlayerGame";
import { isPlayableMatchReport } from "../game/matchReportRecovery";
import { tacticOptions, type TeamTactics } from "../game/teamTactics";
export type NextFriendlyIndex = -3 | -2 | -1;
export function isNextFriendlyIndex(
  value: unknown,
): value is NextFriendlyIndex {
  return value === -3 || value === -2 || value === -1;
}
export type CareerID = string & { readonly __careerID: unique symbol };
export type LocalOrigin = Readonly<{
  expectedNativeAccountEpoch: string;
  expectedViewEpoch: string;
}>;
export type LocalSelection = {
  starting: number[];
  bench: number[];
  formation: string;
  mentality: string;
  tactics: TeamTactics;
  individual_tactics: Record<string, Partial<TeamTactics>>;
  planned_substitutions: {
    outgoing_player_key: number;
    incoming_player_key: number;
    earliest_minute: number;
    new_formation?: string;
    new_slot_index?: number;
  }[];
};
export type LocalCareer = {
  id: CareerID;
  name: string;
  club_name: string;
  season: number;
  game_week: number;
  last_saved_at: null;
  save_mode: "current-only";
};
export type LocalCareerSummary = {
  id: CareerID;
  name: string;
  clubName: string;
  season: number;
  displayedWeek: number;
  careerBlobRevision: number;
};
export type LocalNamedManualSave = { name: string; savedAt: string };
export type BackendLocalCareerSummary = LocalCareerSummary & {
  namedSaveSlots?: LocalNamedManualSave[];
};
export type LocalPending = {
  action: string;
  compatibility: "compatible" | "incompatible" | "unavailable";
  canFinish: boolean;
};
export type LocalSetup = {
  countryOptions: {
    optionID: string;
    label: string;
    code: string;
    playable: boolean;
  }[];
  clubOptions: {
    optionID: string;
    label: string;
    division: string;
    countryOptionID: string | null;
    playable: boolean;
    kind: "club" | "customName";
  }[];
};
const libraryCapabilityKeys = [
  "createCareer",
  "loadCareer",
  "resumeCurrent",
  "finishPending",
  "currentSave",
  "namedSaveSlots",
  "deleteCareer",
] as const;
const careerCapabilityKeys = [
  "teamAdvice",
  "playFirstFriendly",
  "playNextFriendly",
  "processWeekly",
  "acknowledgeWeekly",
  "renewExpiredPlayer",
  "releaseExpiredPlayer",
  "signTrialist",
  "retainTrialist",
  "releaseTrialist",
  "keepOffersOpen",
  "currentSave",
  "finishPending",
  "namedSaveSlots",
  "deleteCareer",
] as const;
const managedEconomyCapabilityKeys = [
  "listPlayer",
  "withdrawListing",
  "shortlistPlayer",
  "removeShortlistPlayer",
  "acceptIncomingOffer",
  "rejectIncomingOffer",
  "moveToReserves",
  "moveToMainSquad",
  "bidPlayer",
  "offerTransferContract",
  "reopenTransferContract",
  "cancelTransferContract",
  "negotiateFreeAgent",
  "offerFreeAgentContract",
  "reopenFreeAgentContract",
  "cancelFreeAgentContract",
  "renewPlayer",
  "releasePlayer",
  "reallocateWageBudget",
  "allocateBudget",
  "addTrialist",
  "setDevelopmentPlan",
  "advanceUnemployedWeek",
  "acknowledgeAppointment",
  "setJobInterest",
  "applyJob",
  "respondJobOffer",
  "respondApproach",
  "requestStadium",
  "setLiveFormation",
  "makeLiveSubstitution",
] as const;
export type LocalLibraryCapabilities = Record<
  (typeof libraryCapabilityKeys)[number],
  boolean
>;
export type LocalCareerCapabilities = Record<
  (typeof careerCapabilityKeys)[number],
  boolean
> & Partial<Record<(typeof managedEconomyCapabilityKeys)[number], boolean>>;
type BackendLocalCareerCapabilities = Record<
  | (typeof careerCapabilityKeys)[number]
  | (typeof managedEconomyCapabilityKeys)[number]
  | "playMatch"
  | "advancePreseasonWeek",
  boolean
>;
type ContextFields = {
  schemaVersion: 1;
  accountRevision: number;
  nativeAccountEpoch: string;
  viewEpoch: string;
  draftScope: string;
};
export type LocalLibraryV1 = ContextFields & {
  credits: Credits;
  careers: LocalCareerSummary[];
  currentCareerID: CareerID | null;
  pendingAction: LocalPending | null;
  setup: LocalSetup;
  capabilities: LocalLibraryCapabilities;
};
export type BackendLocalLibraryV2 = Omit<LocalLibraryV1, "schemaVersion" | "careers"> & { schemaVersion: 2; careers: BackendLocalCareerSummary[] };
export type LocalLibrary = LocalLibraryV1 | BackendLocalLibraryV2;
export type LocalCompact = {
  fixture_index: number;
  fixture_date: string;
  competition: string;
  competition_round: number;
  home_club: string;
  away_club: string;
  home_goals: number;
  away_goals: number;
  penalties: { home: number; away: number; winner: "home" | "away" } | null;
  timeline: { action_id: string; minute: number; commentary: string }[];
};
export type LocalWeekly = {
  opening_balance: number;
  closing_balance: number;
  market_tick: number;
  entries: {
    tick: number;
    category: string;
    amount_minor_units: number;
    balance_minor_units: number;
    description: string;
  }[];
  transfer_budget_minor_units: number;
  wage_budget_minor_units: number;
  weekly_payroll_minor_units: number;
  wage_variance_minor_units: number;
  chairman_warning: string | null;
  computer_transfers: {
    player_name: string;
    position: string;
    from_club: string;
    to_club: string;
  }[];
};
export type LocalSnapshotV1 = ContextFields & {
  careerBlobRevision: number;
  career: LocalCareer;
  credits: Credits;
  football: Football;
  economy: Economy;
  living: LivingCareer;
  selection: LocalSelection | null;
  presentation:
    | null
    | { kind: "full"; report: MatchReport }
    | { kind: "compact"; summary: LocalCompact };
  weekly: LocalWeekly | null;
  continuation:
    | "office"
    | "matchPresentation"
    | "weeklyDue"
    | "weeklyPresentation"
    | "requiredChoices";
  capabilities: LocalCareerCapabilities;
  pendingAction: LocalPending | null;
};
export type BackendLiveManagement = {version:number;fixture_index:number;formation:string;tactics:TeamTactics;substitutions_used:number;lineup:{selection_key:number;name:string;engine_name:string;position:string;assigned_role:string;suitability:string;skill:string;frame_anchor:{x:number;y:number}}[]};
export type BackendLocalSnapshotV2 = Omit<LocalSnapshotV1, "schemaVersion" | "capabilities"> & { schemaVersion: 2; capabilities: BackendLocalCareerCapabilities;liveManagement:BackendLiveManagement|null };
export type LocalSnapshot = LocalSnapshotV1 | BackendLocalSnapshotV2;
export type LocalAdviceV1 = ContextFields & {
  careerBlobRevision: number;
  careerID: CareerID;
  selection: LocalSelection;
};
export type BackendLocalAdviceV2 = Omit<LocalAdviceV1, "schemaVersion"> & { schemaVersion: 2 };
export type LocalAdvice = LocalAdviceV1 | BackendLocalAdviceV2;
export type LocalDisposition =
  | "rejectedBeforeAcceptance"
  | "outcomeUnknown"
  | "readUnavailable"
  | "snapshotUnavailable"
  | "recoveryUnavailable"
  | "contextInvalid";
export class LocalGameError extends Error {
  readonly code: string;
  readonly disposition: LocalDisposition;
  constructor(code: string, disposition: LocalDisposition) {
    super(localErrorMessage(code, disposition));
    this.name = "LocalGameError";
    this.code = code;
    this.disposition = disposition;
  }
}
function localErrorMessage(code: string, disposition: LocalDisposition) {
  if (code === "nativeIdentityRequired")
    return "Use Sign in with Apple to open your local careers.";
  if (disposition === "contextInvalid")
    return "The native account or document changed. Reopen the local game.";
  if (disposition === "outcomeUnknown")
    return "The local save outcome is unknown. Refresh for free before another instruction.";
  if (disposition === "snapshotUnavailable")
    return "The game was saved but its view is unavailable. Refresh the saved game for free.";
  if (disposition === "recoveryUnavailable")
    return "The interrupted local action is unavailable. Its original saved inputs have been preserved.";
  if (code === "insufficientCredits")
    return "No local load credit is available.";
  if (code === "retainedArchive")
    return "This imported career has retained archives, so it cannot be retired. Its career and archives are unchanged.";
  if (code === "staleRevision")
    return "The local career changed. Refresh for free and choose your instruction again.";
  if (code === "busy")
    return "A local instruction is still running. Wait before another instruction.";
  if (code === "unsupportedProgression" || code === "unsupportedAction")
    return "This instruction is unavailable in the current local game.";
  return disposition === "rejectedBeforeAcceptance"
    ? "The local instruction was not accepted. Check the displayed team or terms."
    : "The local game is unavailable. Refresh for free when native storage is available.";
}
const rejectedCodes = [
  "invalidRequest",
  "unsupportedSchema",
  "unsupportedAction",
  "invalidSetupOption",
  "invalidSelection",
  "invalidTerms",
  "unsupportedProgression",
  "staleRevision",
  "busy",
  "insufficientCredits",
  "unknownCareer",
  "noCurrentCareer",
  "pendingAction",
  "unsupportedSize",
  "domainRejected",
  "retainedArchive",
  "appleSignInCancelled",
  "appleSignInUnavailable",
];
const readCodes: Record<string, readonly string[]> = {
  readUnavailable: [
    "protectedDataUnavailable",
    "claimUnavailable",
    "corruptStore",
    "uninitializedStore",
    "busy",
    "staleRevision",
    "noCurrentCareer",
    "projectionUnavailable",
    "incompatibleRecovery",
    "recoveryFailed",
  ],
  snapshotUnavailable: [
    "projectionUnavailable",
    "protectedDataUnavailable",
    "staleRevision",
  ],
  recoveryUnavailable: [
    "incompatibleRecovery",
    "recoveryFailed",
    "corruptStore",
    "protectedDataUnavailable",
    "claimUnavailable",
  ],
  contextInvalid: ["contextInvalid", "nativeIdentityRequired"],
};
const pendingActions = [
  "createLocalCareer",
  "playLocalFirstFriendly",
  "playLocalNextFriendly",
  "processLocalWeekly",
  "acknowledgeLocalWeekly",
  "renewLocalExpiredPlayer",
  "releaseLocalExpiredPlayer",
  "signLocalTrialist",
  "retainLocalTrialist",
  "releaseLocalTrialist",
  "keepLocalOffersOpen",
  "saveLocalCareer",
];
const formations = [
  "4-4-2",
  "4-4-2-standard",
  "4-4-2-diamond",
  "4-4-2-wingers",
  "4-4-2-cf",
  "4-4-2-dm",
  "4-4-2-am",
  "4-3-3",
  "3-4-3-standard",
  "3-4-3-diamond",
  "3-5-2",
  "3-5-2-cf",
  "4-5-1",
  "4-2-3-1",
  "4-2-3-1-cf",
  "4-3-2-1",
  "4-3-2-1-cf",
  "5-3-2",
  "5-4-1",
];
const record = (x: unknown): x is Record<string, unknown> =>
  typeof x === "object" && x !== null && !Array.isArray(x);
const exact = (x: Record<string, unknown>, keys: readonly string[]) =>
  Object.keys(x).length === keys.length &&
  Object.keys(x).every((k) => keys.includes(k));
const integer = (x: unknown, minimum = 0): x is number =>
  Number.isSafeInteger(x) && (x as number) >= minimum;
const signed = (x: unknown): x is number =>
  integer(x, -Number.MAX_SAFE_INTEGER);
const text = (x: unknown, max = 4096): x is string =>
  typeof x === "string" &&
  x.length > 0 &&
  new TextEncoder().encode(x).length <= max;
const uuid = (x: unknown): x is CareerID =>
  typeof x === "string" &&
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/.test(x);
const hash = (x: unknown) => typeof x === "string" && /^[0-9a-f]{64}$/.test(x);
const optionID = (x: unknown) =>
  typeof x === "string" && /^[A-Za-z0-9._:-]{1,128}$/.test(x);
const nullable = (x: unknown, check: (v: unknown) => boolean) =>
  x === null || check(x);
const array = (x: unknown, check: (v: unknown) => boolean): boolean =>
  Array.isArray(x) && x.every((value) => check(value));
class LocalProtocolFailure extends LocalGameError {
  constructor() {
    super("projectionUnavailable", "readUnavailable");
  }
}
const malformed = () => new LocalProtocolFailure();
function inputValid(value: unknown): asserts value {
  if (!value)
    throw new LocalGameError("invalidRequest", "rejectedBeforeAcceptance");
}
function requireValid(value: unknown): asserts value {
  if (!value) throw malformed();
}
function finiteTree(x: unknown, depth = 0): boolean {
  if (depth > 100) return false;
  if (typeof x === "number") return Number.isFinite(x);
  if (x === null || typeof x === "string" || typeof x === "boolean")
    return true;
  if (Array.isArray(x)) return x.every((v) => finiteTree(v, depth + 1));
  return record(x) && Object.values(x).every((v) => finiteTree(v, depth + 1));
}
function fields(
  x: unknown,
  shape: Record<string, (v: unknown) => boolean>,
): x is Record<string, unknown> {
  return (
    record(x) &&
    Object.entries(shape).every(
      ([key, check]) => Object.hasOwn(x, key) && check(x[key]),
    )
  );
}
function context(x: Record<string, unknown>, version: 1 | 2 = 1) {
  return (
    x.schemaVersion === version &&
    integer(x.accountRevision, 1) &&
    text(x.nativeAccountEpoch, 128) &&
    text(x.viewEpoch, 128) &&
    hash(x.draftScope)
  );
}
function credits(x: unknown) {
  return (
    record(x) &&
    exact(x, ["balance", "unlimited"]) &&
    integer(x.balance) &&
    x.unlimited === false
  );
}
function capabilities(x: unknown, keys: readonly string[], managedSaves = false) {
  return (
    record(x) &&
    exact(x, keys) &&
    Object.values(x).every((v) => typeof v === "boolean") &&
    (managedSaves || (x.namedSaveSlots === false && x.deleteCareer === false))
  );
}
function pending(x: unknown): boolean {
  return (
    x === null ||
    (record(x) &&
      exact(x, ["action", "compatibility", "canFinish"]) &&
      pendingActions.includes(String(x.action)) &&
      ["compatible", "incompatible", "unavailable"].includes(
        String(x.compatibility),
      ) &&
      typeof x.canFinish === "boolean" &&
      (!x.canFinish || x.compatibility === "compatible"))
  );
}
function setup(x: unknown): boolean {
  if (
    !record(x) ||
    !exact(x, ["countryOptions", "clubOptions"]) ||
    !Array.isArray(x.countryOptions) ||
    !Array.isArray(x.clubOptions)
  )
    return false;
  const countries = x.countryOptions,
    clubs = x.clubOptions;
  return (
    countries.every(
      (v) =>
        record(v) &&
        exact(v, ["optionID", "label", "code", "playable"]) &&
        optionID(v.optionID) &&
        text(v.label) &&
        text(v.code, 128) &&
        typeof v.playable === "boolean",
    ) &&
    new Set(countries.map((v) => v.optionID)).size === countries.length &&
    clubs.every(
      (v) =>
        record(v) &&
        exact(v, [
          "optionID",
          "label",
          "division",
          "countryOptionID",
          "playable",
          "kind",
        ]) &&
        optionID(v.optionID) &&
        text(v.label) &&
        text(v.division) &&
        (v.countryOptionID === null ||
          countries.some((c) => c.optionID === v.countryOptionID)) &&
        typeof v.playable === "boolean" &&
        ["club", "customName"].includes(String(v.kind)),
    ) &&
    new Set(clubs.map((v) => v.optionID)).size === clubs.length
  );
}
function validateSelection(x: unknown, requiresXI: boolean): LocalSelection {
  requireValid(
    record(x) &&
      exact(x, [
        "starting",
        "bench",
        "formation",
        "mentality",
        "tactics",
        "individual_tactics",
        "planned_substitutions",
      ]),
  );
  const v = x as Record<string, unknown>;
  const team = (value: unknown, sparse = false) =>
    record(value) &&
    (sparse ||
      exact(
        value,
        tacticOptions.map((t) => t.key),
      )) &&
    Object.entries(value).every(([key, option]) =>
      tacticOptions.some(
        (t) => t.key === key && t.options.some(([o]) => o === option),
      ),
    );
  requireValid(
    Array.isArray(v.starting) &&
      (requiresXI ? v.starting.length === 11 : v.starting.length <= 11) &&
      v.starting.every((k) => integer(k)) &&
      Array.isArray(v.bench) &&
      v.bench.length <= 5 &&
      v.bench.every((k) => integer(k)) &&
      new Set([...v.starting, ...v.bench]).size ===
        v.starting.length + v.bench.length &&
      formations.includes(String(v.formation)) &&
      ["defensive", "cautious", "balanced", "attacking", "all-out"].includes(
        String(v.mentality),
      ) &&
      team(v.tactics) &&
      record(v.individual_tactics) &&
      Object.entries(v.individual_tactics).every(
        ([k, t]) =>
          /^(0|[1-9]\d*)$/.test(k) && integer(Number(k)) && team(t, true),
      ) &&
      Array.isArray(v.planned_substitutions) &&
      v.planned_substitutions.length <= 3,
  );
  const plans = v.planned_substitutions as Record<string, unknown>[];
  requireValid(
    plans.every(
      (p) =>
        record(p) &&
        exact(p, [
          "outgoing_player_key",
          "incoming_player_key",
          "earliest_minute",
          ...["new_formation", "new_slot_index"].filter((k) =>
            Object.hasOwn(p, k),
          ),
        ]) &&
        integer(p.outgoing_player_key) &&
        integer(p.incoming_player_key) &&
        p.outgoing_player_key !== p.incoming_player_key &&
        integer(p.earliest_minute, 1) &&
        p.earliest_minute <= 120 &&
        (p.new_formation === undefined ||
          formations.includes(String(p.new_formation))) &&
        (p.new_slot_index === undefined ||
          (integer(p.new_slot_index) && p.new_slot_index <= 10)),
    ) &&
      new Set(plans.map((p) => p.outgoing_player_key)).size === plans.length &&
      new Set(plans.map((p) => p.incoming_player_key)).size === plans.length,
  );
  return x as LocalSelection;
}
export function validateLocalSelection(x: unknown): LocalSelection { return validateSelection(x, true); }
export function validateBackendLocalSelection(x: unknown, requiresXI = true): LocalSelection { return validateSelection(x, requiresXI); }
function compact(x: unknown): x is LocalCompact {
  if (
    !record(x) ||
    !exact(x, [
      "fixture_index",
      "fixture_date",
      "competition",
      "competition_round",
      "home_club",
      "away_club",
      "home_goals",
      "away_goals",
      "penalties",
      "timeline",
    ]) ||
    !signed(x.fixture_index) ||
    !integer(x.competition_round, 1) ||
    !text(x.fixture_date, 10) ||
    !/^\d{4}-\d{2}-\d{2}$/.test(x.fixture_date) ||
    !Number.isFinite(Date.parse(`${x.fixture_date}T00:00:00Z`)) ||
    new Date(`${x.fixture_date}T00:00:00Z`).toISOString().slice(0, 10) !==
      x.fixture_date ||
    ![x.competition, x.home_club, x.away_club].every((v) => text(v)) ||
    !integer(x.home_goals) ||
    !integer(x.away_goals) ||
    !Array.isArray(x.timeline) ||
    x.timeline.length > 1000 ||
    !x.timeline.every(
      (a, i) =>
        record(a) &&
        exact(a, ["action_id", "minute", "commentary"]) &&
        a.action_id === `A${String(i + 1).padStart(3, "0")}` &&
        integer(a.minute) &&
        a.minute <= 180 &&
        text(a.commentary),
    )
  )
    return false;
  return (
    x.penalties === null ||
    (record(x.penalties) &&
      exact(x.penalties, ["home", "away", "winner"]) &&
      integer(x.penalties.home) &&
      integer(x.penalties.away) &&
      x.penalties.home !== x.penalties.away &&
      x.penalties.winner ===
        (x.penalties.home > x.penalties.away ? "home" : "away"))
  );
}
function weekly(x: unknown): x is LocalWeekly {
  if (
    !record(x) ||
    !exact(x, [
      "opening_balance",
      "closing_balance",
      "market_tick",
      "entries",
      "transfer_budget_minor_units",
      "wage_budget_minor_units",
      "weekly_payroll_minor_units",
      "wage_variance_minor_units",
      "chairman_warning",
      "computer_transfers",
    ]) ||
    !signed(x.opening_balance) ||
    !signed(x.closing_balance) ||
    !integer(x.market_tick) ||
    ![
      x.transfer_budget_minor_units,
      x.wage_budget_minor_units,
      x.weekly_payroll_minor_units,
    ].every((v) => integer(v)) ||
    !signed(x.wage_variance_minor_units) ||
    BigInt(x.wage_variance_minor_units) !==
      BigInt(x.wage_budget_minor_units as number) -
        BigInt(x.weekly_payroll_minor_units as number) ||
    !nullable(x.chairman_warning, (v) => text(v)) ||
    !Array.isArray(x.entries) ||
    x.entries.length > 260 ||
    !array(x.computer_transfers, (v) =>
      fields(v, {
        player_name: text,
        position: text,
        from_club: text,
        to_club: text,
      }),
    )
  )
    return false;
  let balance = BigInt(x.opening_balance);
  for (const row of x.entries) {
    if (
      !record(row) ||
      !exact(row, [
        "tick",
        "category",
        "amount_minor_units",
        "balance_minor_units",
        "description",
      ]) ||
      row.tick !== x.market_tick ||
      !signed(row.amount_minor_units) ||
      !signed(row.balance_minor_units) ||
      !text(row.category) ||
      !text(row.description)
    )
      return false;
    balance += BigInt(row.amount_minor_units);
    if (balance !== BigInt(row.balance_minor_units)) return false;
  }
  return balance === BigInt(x.closing_balance);
}
function publicViews(x: Record<string, unknown>): boolean {
  const f = x.football,
    e = x.economy,
    l = x.living;
  if (
    !record(f) ||
    !exact(f, ["club", "squad", "divisions", "fixtures", "calendar"]) ||
    !fields(f.club, {
      name: text,
      division: text,
      reputation: text,
      stadium_capacity: integer,
    }) ||
    !fields(f.squad, {
      club_name: text,
      main_squad_limit: integer,
      overall_squad_limit: integer,
      main_squad_count: integer,
      reserve_squad_count: integer,
      players: (v) =>
        array(v, (p) =>
          fields(p, {
            selection_key: integer,
            name: text,
            position: text,
            proficiency: text,
            preferred_foot: text,
            age: integer,
            country: text,
            valuation_minor_units: integer,
            skill: text,
            skills: record,
            scout_report: record,
            condition: text,
            form: text,
            confidence: text,
            availability: text,
            squad_status: (s) => s === "main" || s === "reserve",
            suspension_matches: integer,
            international_call_up: (s) => typeof s === "boolean",
            role: text,
            contract: text,
            statistics: record,
          }),
        ),
    }) ||
    !array(f.divisions, (v) =>
      fields(v, {
        name: text,
        table: (t) =>
          array(t, (r) =>
            fields(r, {
              club_name: text,
              played: integer,
              won: integer,
              drawn: integer,
              lost: integer,
              goals_for: integer,
              goals_against: integer,
              points: signed,
              records: record,
            }),
          ),
      }),
    ) ||
    !array(f.fixtures, (v) =>
      fields(v, {
        fixture_index: signed,
        competition: text,
        round: integer,
        date: text,
        home_club: text,
        away_club: text,
        home_goals: (n) => nullable(n, integer),
        away_goals: (n) => nullable(n, integer),
        playable: (n) => typeof n === "boolean",
      }),
    ) ||
    !fields(f.calendar, {
      calendar: (v) =>
        fields(v, {
          season: integer,
          week: integer,
          stage: text,
          friendly_opponents: (a) => array(a, text),
        }),
      competitions: (a) => array(a, text),
      cups: Array.isArray,
      competition_details: Array.isArray,
    })
  )
    return false;
  if (
    !fields(e, {
      finance: (v) =>
        fields(v, {
          cash_minor_units: signed,
          transfer_budget_minor_units: integer,
          wage_budget_minor_units: integer,
          overdraft_limit_minor_units: integer,
          embargo: (b) => typeof b === "boolean",
          registration_limit: integer,
          squad_limit: integer,
          main_squad_count: integer,
          reserve_squad_count: integer,
          overall_squad_count: integer,
          market_tick: integer,
          ledger: Array.isArray,
          pending_bids: Array.isArray,
          free_agent_negotiations: Array.isArray,
        }),
      market: Array.isArray,
      squad_contracts: Array.isArray,
      youth_players: Array.isArray,
      club_finances: record,
      club_directory: Array.isArray,
      free_agents: Array.isArray,
      incoming_offers: Array.isArray,
    })
  )
    return false;
  return fields(l, {
    manager: (v) =>
      fields(v, {
        status: text,
        club_name: (a) => nullable(a, text),
        reputation: record,
        seasons: integer,
        matches: integer,
        wins: integer,
        trophies: integer,
        history: Array.isArray,
      }),
    board: (v) =>
      fields(v, {
        objective: text,
        confidence: integer,
        warning: (a) => nullable(a, text),
        dismissed: (b) => typeof b === "boolean",
        chairman: record,
      }),
    youth: (v) =>
      fields(v, {
        trialist_limit: integer,
        pending_review_count: integer,
        under_18_limit: integer,
        under_18_count: integer,
        senior_limit: integer,
        senior_count: integer,
        trialists: Array.isArray,
      }),
    stadium: record,
    job_search: record,
    season: integer,
    week: integer,
    stage: text,
  });
}
export function decodeLocalLibrary(x: unknown): LocalLibraryV1 {
  requireValid(
    record(x) &&
      exact(x, [
        "schemaVersion",
        "accountRevision",
        "nativeAccountEpoch",
        "viewEpoch",
        "draftScope",
        "credits",
        "careers",
        "currentCareerID",
        "pendingAction",
        "setup",
        "capabilities",
      ]) &&
      context(x) &&
      credits(x.credits) &&
      capabilities(x.capabilities, libraryCapabilityKeys) &&
      pending(x.pendingAction) &&
      setup(x.setup) &&
      Array.isArray(x.careers),
  );
  const v = x as Record<string, unknown>,
    list = v.careers as Record<string, unknown>[];
  requireValid(
    list.every(
      (c) =>
        record(c) &&
        exact(c, [
          "id",
          "name",
          "clubName",
          "season",
          "displayedWeek",
          "careerBlobRevision",
        ]) &&
        uuid(c.id) &&
        text(c.name, 128) &&
        text(c.clubName) &&
        integer(c.season, 1) &&
        integer(c.displayedWeek, 1) &&
        integer(c.careerBlobRevision, 1) &&
        (c.careerBlobRevision as number) <= (v.accountRevision as number),
    ) &&
      new Set(list.map((c) => c.id)).size === list.length &&
      (v.currentCareerID === null ||
        (uuid(v.currentCareerID) &&
          list.some((c) => c.id === v.currentCareerID))),
  );
  validatePendingCapabilities(v);
  return x as LocalLibraryV1;
}
function validatePendingCapabilities(v: Record<string, unknown>) {
  const caps = v.capabilities as Record<string, boolean>,
    p = v.pendingAction as LocalPending | null;
  requireValid(caps.finishPending === Boolean(p?.canFinish));
  if (p)
    requireValid(
      Object.entries(caps).every(
        ([k, b]) =>
          k === "finishPending" || k === "resumeCurrent" || b === false,
      ),
    );
}
function validateSnapshot(x: unknown, version: 1 | 2, capKeys: readonly string[], pendingValue: (v: unknown) => boolean): LocalSnapshot {
  requireValid(
    record(x) &&
      exact(x, [
        "schemaVersion",
        "accountRevision",
        "careerBlobRevision",
        "nativeAccountEpoch",
        "viewEpoch",
        "draftScope",
        "career",
        "credits",
        "football",
        "economy",
        "living",
        "selection",
        "presentation",
        "weekly",
        "continuation",
        "capabilities",
        "pendingAction",
        ...(version === 2 ? ["liveManagement"] : []),
      ]) &&
      context(x, version) &&
      integer(x.careerBlobRevision, 1) &&
      x.careerBlobRevision <= (x.accountRevision as number) &&
      credits(x.credits) &&
      capabilities(x.capabilities, capKeys, version === 2) &&
      pendingValue(x.pendingAction) &&
      record(x.career) &&
      exact(x.career, [
        "id",
        "name",
        "club_name",
        "season",
        "game_week",
        "last_saved_at",
        "save_mode",
      ]) &&
      uuid(x.career.id) &&
      text(x.career.name, 128) &&
      text(x.career.club_name) &&
      integer(x.career.season, 1) &&
      integer(x.career.game_week, 1) &&
      x.career.last_saved_at === null &&
      x.career.save_mode === "current-only" &&
      [
        "office",
        "matchPresentation",
        "weeklyDue",
        "weeklyPresentation",
        "requiredChoices",
      ].includes(String(x.continuation)) &&
      publicViews(x) &&
      finiteTree(x),
  );
  const v = x as Record<string, unknown>;
  if(version===2) requireValid(v.liveManagement===null || liveManagement(v.liveManagement));
  if (v.selection !== null) version === 2 ? validateBackendLocalSelection(v.selection, false) : validateLocalSelection(v.selection);
  requireValid(v.weekly === null || weekly(v.weekly));
  requireValid(
    v.presentation === null ||
      (record(v.presentation) &&
        ((v.presentation.kind === "full" &&
          exact(v.presentation, ["kind", "report"]) &&
          isPlayableMatchReport(v.presentation.report)) ||
          (v.presentation.kind === "compact" &&
            exact(v.presentation, ["kind", "summary"]) &&
            compact(v.presentation.summary)))),
  );
  validatePendingCapabilities(v);
  const caps = v.capabilities as LocalCareerCapabilities;
  requireValid(!(caps.playFirstFriendly && caps.playNextFriendly));
  if (version === 2) requireValid(!caps.playFirstFriendly && !caps.playNextFriendly);
  if (v.pendingAction === null) {
    requireValid(v.continuation !== "weeklyPresentation" || v.weekly !== null);
    requireValid(
      !["matchPresentation", "weeklyDue"].includes(String(v.continuation)) ||
        v.presentation !== null,
    );
  }
  requireValid(
    (v.football as Football).club.name === (v.career as LocalCareer).club_name,
  );
  return x as LocalSnapshot;
}
export function decodeLocalSnapshot(x: unknown): LocalSnapshotV1 {
  return validateSnapshot(x, 1, careerCapabilityKeys, pending) as LocalSnapshotV1;
}
export function decodeBackendLocalSnapshot(x: unknown, pendingValue: (v: unknown) => boolean): BackendLocalSnapshotV2 {
  return validateSnapshot(x, 2, [...careerCapabilityKeys, "playMatch", "advancePreseasonWeek", ...managedEconomyCapabilityKeys], pendingValue) as BackendLocalSnapshotV2;
}
function liveManagement(value:unknown):value is BackendLiveManagement {
  const tactics=(candidate:unknown)=>record(candidate)&&exact(candidate,tacticOptions.map(item=>item.key))&&tacticOptions.every(item=>item.options.some(([option])=>candidate[item.key]===option));
  if(!record(value)||!exact(value,["version","fixture_index","formation","tactics","substitutions_used","lineup"])||!integer(value.version,1)||!signed(value.fixture_index)||value.fixture_index<(-4)||!formations.includes(value.formation as typeof formations[number])||!tactics(value.tactics)||!integer(value.substitutions_used)||value.substitutions_used>3||!Array.isArray(value.lineup)||value.lineup.length!==11)return false;
  const keys=new Set<number>();
  return value.lineup.every(player=>record(player)&&exact(player,["selection_key","name","engine_name","position","assigned_role","suitability","skill","frame_anchor"])&&integer(player.selection_key)&&!keys.has(player.selection_key)&&(keys.add(player.selection_key),true)&&[player.name,player.engine_name,player.position,player.assigned_role,player.suitability,player.skill].every(text)&&record(player.frame_anchor)&&exact(player.frame_anchor,["x","y"])&&integer(player.frame_anchor.x)&&player.frame_anchor.x<=100&&integer(player.frame_anchor.y)&&player.frame_anchor.y<=100);
}
function validateAdvice(x: unknown, version: 1 | 2): LocalAdvice {
  requireValid(
    record(x) &&
      exact(x, [
        "schemaVersion",
        "accountRevision",
        "careerBlobRevision",
        "nativeAccountEpoch",
        "viewEpoch",
        "draftScope",
        "careerID",
        "selection",
      ]) &&
      context(x, version) &&
      integer(x.careerBlobRevision, 1) &&
      x.careerBlobRevision <= (x.accountRevision as number) &&
      uuid(x.careerID),
  );
  validateLocalSelection(x.selection);
  return x as LocalAdvice;
}
function decodeAdvice(x: unknown): LocalAdviceV1 { return validateAdvice(x, 1) as LocalAdviceV1; }
export function decodeBackendLocalAdvice(x: unknown): BackendLocalAdviceV2 { return validateAdvice(x, 2) as BackendLocalAdviceV2; }
export function localOrigin(value: {
  nativeAccountEpoch: string;
  viewEpoch: string;
}): LocalOrigin {
  return {
    expectedNativeAccountEpoch: value.nativeAccountEpoch,
    expectedViewEpoch: value.viewEpoch,
  };
}
export function localBridge(
  value: unknown,
):
  | { request: (message: Record<string, unknown>) => Promise<unknown> }
  | undefined {
  return record(value) &&
    value.version === 1 &&
    typeof value.request === "function"
    ? {
        request: value.request.bind(value) as (
          message: Record<string, unknown>,
        ) => Promise<unknown>,
      }
    : undefined;
}
export function createLocalGamePlatform(
  bridge: { request: (message: Record<string, unknown>) => Promise<unknown> },
  onContextInvalid: () => void = () => {},
) {
  let bound:
      | { nativeAccountEpoch: string; viewEpoch: string; draftScope: string }
      | undefined,
    hasBound = false,
    invalid = false,
    unknownWrite = false,
    inFlight = false,
    lastAccountRevision = 0;
  const careerRevisions = new Map<CareerID, number>();
  function invalidate() {
    invalid = true;
    bound = undefined;
    onContextInvalid();
  }
  function checkOrigin(origin: LocalOrigin | undefined, bootstrap = false) {
    if (
      invalid ||
      (!origin && (!bootstrap || hasBound)) ||
      (origin &&
        (!bound ||
          origin.expectedNativeAccountEpoch !== bound.nativeAccountEpoch ||
          origin.expectedViewEpoch !== bound.viewEpoch))
    )
      throw new LocalGameError("contextInvalid", "contextInvalid");
  }
  async function perform(
    kind: "library" | "snapshot" | "advice" | "identityTransition" | "resume",
    action: string,
    args: Record<string, unknown>,
    origin?: LocalOrigin,
    mutation = false,
    bootstrap = false,
  ) {
    checkOrigin(origin, bootstrap);
    if (inFlight) throw new LocalGameError("busy", "rejectedBeforeAcceptance");
    if (mutation && unknownWrite)
      throw new LocalGameError("persistenceUnknown", "outcomeUnknown");
    const message = { action, ...origin, ...args };
    requireValid(
      new TextEncoder().encode(JSON.stringify(message)).length <= 32768,
    );
    inFlight = true;
    try {
      const raw = await bridge.request(message);
      checkOrigin(origin, bootstrap);
      requireValid(record(raw));
      if (
        [
          "rejectedBeforeAcceptance",
          "outcomeUnknown",
          "unavailableRead",
        ].includes(String(raw.kind))
      ) {
        requireValid(
          exact(raw, ["kind", "error"]) &&
            record(raw.error) &&
            exact(raw.error, ["code", "disposition"]),
        );
        const error = raw.error as {
          code: string;
          disposition: LocalDisposition;
        };
        requireValid(
          (raw.kind === "rejectedBeforeAcceptance" &&
            error.disposition === "rejectedBeforeAcceptance" &&
            rejectedCodes.includes(error.code)) ||
            (raw.kind === "outcomeUnknown" &&
              error.disposition === "outcomeUnknown" &&
              error.code === "persistenceUnknown") ||
            (raw.kind === "unavailableRead" &&
              readCodes[error.disposition]?.includes(error.code)),
        );
        if (error.disposition === "contextInvalid") {
          if (error.code !== "nativeIdentityRequired") invalidate();
        }
        if (
          [
            "outcomeUnknown",
            "snapshotUnavailable",
            "recoveryUnavailable",
          ].includes(error.disposition)
        )
          unknownWrite = true;
        throw new LocalGameError(error.code, error.disposition);
      }
      requireValid(
        (kind === "resume"
          ? raw.kind === "snapshot" || raw.kind === "library"
          : raw.kind === kind) &&
          exact(
            raw,
            kind === "identityTransition" ? ["kind"] : ["kind", "value"],
          ),
      );
      if (kind === "identityTransition") {
        invalidate();
        return;
      }
      const replyKind = kind === "resume" ? raw.kind : kind;
      const value =
        replyKind === "library"
          ? decodeLocalLibrary(raw.value)
          : replyKind === "snapshot"
            ? decodeLocalSnapshot(raw.value)
            : decodeAdvice(raw.value);
      if (kind === "resume")
        requireValid(
          replyKind === "snapshot"
            ? (value as LocalSnapshot).pendingAction === null
            : (value as LocalLibrary).pendingAction !== null ||
                (value as LocalLibrary).currentCareerID === null,
        );
      if (origin) {
        if (
          value.nativeAccountEpoch !== origin.expectedNativeAccountEpoch ||
          value.viewEpoch !== origin.expectedViewEpoch ||
          value.draftScope !== bound?.draftScope
        ) {
          invalidate();
          throw new LocalGameError("contextInvalid", "contextInvalid");
        }
      } else {
        requireValid(!hasBound && kind === "library");
        bound = {
          nativeAccountEpoch: value.nativeAccountEpoch,
          viewEpoch: value.viewEpoch,
          draftScope: value.draftScope,
        };
        hasBound = true;
      }
      const expectedCareerID = args.careerID ?? args.ownedCareerID;
      if (typeof expectedCareerID === "string") {
        requireValid(
          replyKind === "snapshot"
            ? (value as LocalSnapshot).career.id === expectedCareerID
            : replyKind === "advice" &&
                (value as LocalAdvice).careerID === expectedCareerID,
        );
      }
      if (action === "playLocalNextFriendly") {
        requireValid(
          replyKind === "snapshot" && isNextFriendlyIndex(args.fixtureIndex),
        );
        const snapshot = value as LocalSnapshot;
        requireValid(
          snapshot.continuation === "matchPresentation" &&
            snapshot.weekly === null &&
            snapshot.presentation !== null,
        );
        const shown =
          snapshot.presentation.kind === "full"
            ? snapshot.presentation.report
            : snapshot.presentation.summary;
        const round =
          args.fixtureIndex === -3 ? 2 : args.fixtureIndex === -2 ? 3 : 4;
        requireValid(
          record(shown) &&
            shown.fixture_index === args.fixtureIndex &&
            shown.competition_round === round &&
            shown.competition === "Pre-season friendly",
        );
      }
      requireValid(value.accountRevision >= lastAccountRevision);
      if (replyKind === "snapshot") {
        const snapshot = value as LocalSnapshot;
        requireValid(
          snapshot.careerBlobRevision >=
            (careerRevisions.get(snapshot.career.id) ?? 0),
        );
        careerRevisions.set(snapshot.career.id, snapshot.careerBlobRevision);
      } else if (replyKind === "library") {
        const library = value as LocalLibrary;
        requireValid(
          library.careers.every(
            (career) =>
              career.careerBlobRevision >=
              (careerRevisions.get(career.id) ?? 0),
          ),
        );
        for (const career of library.careers)
          careerRevisions.set(career.id, career.careerBlobRevision);
      }
      lastAccountRevision = value.accountRevision;
      if (replyKind === "library" || replyKind === "snapshot")
        unknownWrite = false;
      return value;
    } catch (error) {
      if (
        error instanceof LocalGameError &&
        !(error instanceof LocalProtocolFailure)
      )
        throw error;
      if (mutation) {
        unknownWrite = true;
        throw new LocalGameError("persistenceUnknown", "outcomeUnknown");
      }
      throw malformed();
    } finally {
      inFlight = false;
    }
  }
  const currentArgs = (careerID: CareerID, revision: number) => {
    inputValid(uuid(careerID) && integer(revision, 1));
    return { careerID, expectedAccountRevision: revision };
  };
  const snap = async (
    literal: string,
    args: Record<string, unknown>,
    origin: LocalOrigin,
  ) =>
    (await perform("snapshot", literal, args, origin, true)) as LocalSnapshotV1;
  return {
    localLibrary: async (origin?: LocalOrigin) =>
      (await perform(
        "library",
        "localLibrary",
        {},
        origin,
        false,
        !origin,
      )) as LocalLibraryV1,
    resumeLocalCareer: async (origin: LocalOrigin) =>
      (await perform("resume", "resumeLocalCareer", {}, origin)) as
        LocalSnapshotV1 | LocalLibraryV1,
    createLocalCareer: async (
      origin: LocalOrigin,
      args: {
        expectedAccountRevision: number;
        careerName: string;
        clubOptionID: string;
        countryOptionID: string;
        customClubName?: string;
      },
    ) => {
      inputValid(
        integer(args.expectedAccountRevision, 1) &&
          text(args.careerName, 128) &&
          args.careerName.trim().length > 0 &&
          optionID(args.clubOptionID) &&
          optionID(args.countryOptionID) &&
          (args.customClubName === undefined ||
            (text(args.customClubName, 128) &&
              args.customClubName.trim().length > 0)) &&
          exact(args, [
            "expectedAccountRevision",
            "careerName",
            "clubOptionID",
            "countryOptionID",
            ...(Object.hasOwn(args, "customClubName")
              ? ["customClubName"]
              : []),
          ]),
      );
      return snap("createLocalCareer", args, origin);
    },
    loadLocalCareer: async (
      origin: LocalOrigin,
      revision: number,
      ownedCareerID: CareerID,
    ) => {
      inputValid(integer(revision, 1) && uuid(ownedCareerID));
      return snap(
        "loadLocalCareer",
        { expectedAccountRevision: revision, ownedCareerID },
        origin,
      );
    },
    localTeamAdvice: async (
      origin: LocalOrigin,
      id: CareerID,
      revision: number,
      formation: string,
    ) => {
      inputValid(formations.includes(formation));
      return (await perform(
        "advice",
        "localTeamAdvice",
        { ...currentArgs(id, revision), formation },
        origin,
      )) as LocalAdvice;
    },
    playLocalFirstFriendly: async (
      origin: LocalOrigin,
      id: CareerID,
      revision: number,
      selection: LocalSelection,
      playbackMode: string,
    ) => {
      validateLocalSelection(selection);
      inputValid(
        ["full", "key-actions", "critical-only", "instant"].includes(
          playbackMode,
        ),
      );
      return snap(
        "playLocalFirstFriendly",
        { ...currentArgs(id, revision), selection, playbackMode },
        origin,
      );
    },
    playLocalNextFriendly: async (
      origin: LocalOrigin,
      id: CareerID,
      revision: number,
      fixtureIndex: NextFriendlyIndex,
      selection: LocalSelection,
      playbackMode: string,
    ) => {
      inputValid(isNextFriendlyIndex(fixtureIndex));
      validateLocalSelection(selection);
      inputValid(
        ["full", "key-actions", "critical-only", "instant"].includes(
          playbackMode,
        ),
      );
      return snap(
        "playLocalNextFriendly",
        { ...currentArgs(id, revision), fixtureIndex, selection, playbackMode },
        origin,
      );
    },
    processLocalWeekly: (origin: LocalOrigin, id: CareerID, revision: number) =>
      snap("processLocalWeekly", currentArgs(id, revision), origin),
    acknowledgeLocalWeekly: (
      origin: LocalOrigin,
      id: CareerID,
      revision: number,
    ) => snap("acknowledgeLocalWeekly", currentArgs(id, revision), origin),
    renewLocalExpiredPlayer: (
      origin: LocalOrigin,
      id: CareerID,
      revision: number,
      selectionKey: number,
      weeklyWageMinorUnits: number,
      years: number,
      signingFeeMinorUnits: number,
    ) => {
      inputValid(
        integer(selectionKey) &&
          integer(weeklyWageMinorUnits, 1) &&
          integer(years, 1) &&
          years <= 5 &&
          integer(signingFeeMinorUnits),
      );
      return snap(
        "renewLocalExpiredPlayer",
        {
          ...currentArgs(id, revision),
          selectionKey,
          weeklyWageMinorUnits,
          years,
          signingFeeMinorUnits,
        },
        origin,
      );
    },
    releaseLocalExpiredPlayer: (
      origin: LocalOrigin,
      id: CareerID,
      revision: number,
      selectionKey: number,
    ) => {
      inputValid(integer(selectionKey));
      return snap(
        "releaseLocalExpiredPlayer",
        { ...currentArgs(id, revision), selectionKey },
        origin,
      );
    },
    signLocalTrialist: (
      origin: LocalOrigin,
      id: CareerID,
      revision: number,
      trialistKey: string,
    ) => {
      inputValid(/^[A-Za-z0-9._-]{1,50}$/.test(trialistKey));
      return snap(
        "signLocalTrialist",
        { ...currentArgs(id, revision), trialistKey },
        origin,
      );
    },
    retainLocalTrialist: (
      origin: LocalOrigin,
      id: CareerID,
      revision: number,
      trialistKey: string,
    ) => {
      inputValid(/^[A-Za-z0-9._-]{1,50}$/.test(trialistKey));
      return snap(
        "retainLocalTrialist",
        { ...currentArgs(id, revision), trialistKey },
        origin,
      );
    },
    releaseLocalTrialist: (
      origin: LocalOrigin,
      id: CareerID,
      revision: number,
      trialistKey: string,
    ) => {
      inputValid(/^[A-Za-z0-9._-]{1,50}$/.test(trialistKey));
      return snap(
        "releaseLocalTrialist",
        { ...currentArgs(id, revision), trialistKey },
        origin,
      );
    },
    keepLocalOffersOpen: (
      origin: LocalOrigin,
      id: CareerID,
      revision: number,
    ) => snap("keepLocalOffersOpen", currentArgs(id, revision), origin),
    saveLocalCareer: (origin: LocalOrigin, id: CareerID, revision: number) =>
      snap("saveLocalCareer", currentArgs(id, revision), origin),
    finishLocalPendingAction: (origin: LocalOrigin, revision: number) => {
      inputValid(integer(revision, 1));
      return snap(
        "finishLocalPendingAction",
        { expectedAccountRevision: revision },
        origin,
      );
    },
    nativeSignIn: async () => {
      inputValid(!hasBound && !invalid);
      return perform(
        "identityTransition",
        "nativeSignIn",
        {},
        undefined,
        false,
        true,
      );
    },
    nativeSignOut: (origin: LocalOrigin) =>
      perform("identityTransition", "nativeSignOut", {}, origin),
  };
}
type LegacyLocalGamePlatform = ReturnType<typeof createLocalGamePlatform>;
type ConnectedResult<T> = T extends LocalSnapshotV1 ? LocalSnapshot : T extends LocalLibraryV1 ? LocalLibrary : T extends LocalAdviceV1 ? LocalAdvice : T;
export type LocalGamePlatform = {
  [K in Exclude<keyof LegacyLocalGamePlatform, "finishLocalPendingAction">]: LegacyLocalGamePlatform[K] extends (...args: infer A) => Promise<infer R> ? (...args: A) => Promise<ConnectedResult<R>> : LegacyLocalGamePlatform[K];
} & {
  finishLocalPendingAction: (origin: LocalOrigin, revision: number) => Promise<LocalSnapshot | LocalLibrary>;
  playLocalMatch?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, fixtureIndex: number, selection: LocalSelection, playbackMode: string) => Promise<LocalSnapshot>;
  advanceLocalPreseasonWeek?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number) => Promise<LocalSnapshot>;
  saveLocalNamedSlot?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, slotName: string) => Promise<LocalSnapshot>;
  deleteLocalCareer?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number) => Promise<LocalLibrary>;
  listLocalPlayer?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, selectionKey: number) => Promise<LocalSnapshot>;
  withdrawLocalPlayerListing?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, selectionKey: number) => Promise<LocalSnapshot>;
  shortlistLocalPlayer?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, shortlistKey: string) => Promise<LocalSnapshot>;
  removeLocalShortlistPlayer?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, shortlistKey: string) => Promise<LocalSnapshot>;
  acceptLocalIncomingOffer?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, offerKey: string) => Promise<LocalSnapshot>;
  rejectLocalIncomingOffer?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, offerKey: string) => Promise<LocalSnapshot>;
  moveLocalPlayerToReserves?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, selectionKey: number) => Promise<LocalSnapshot>;
  moveLocalPlayerToMainSquad?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, selectionKey: number) => Promise<LocalSnapshot>;
  submitLocalTransferBid?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, selectionKey: number, amountMinorUnits: number) => Promise<LocalSnapshot>;
  offerLocalTransferContract?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, selectionKey: number, weeklyWageMinorUnits: number, years: number, signingFeeMinorUnits: number, agentFeeMinorUnits: number, promisedRole: string) => Promise<LocalSnapshot>;
  reopenLocalTransferContract?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, selectionKey: number) => Promise<LocalSnapshot>;
  cancelLocalTransferContract?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, selectionKey: number) => Promise<LocalSnapshot>;
  negotiateLocalFreeAgent?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, freeAgentKey: string) => Promise<LocalSnapshot>;
  offerLocalFreeAgentContract?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, freeAgentKey: string, weeklyWageMinorUnits: number, years: number, signingFeeMinorUnits: number, agentFeeMinorUnits: number, promisedRole: string) => Promise<LocalSnapshot>;
  reopenLocalFreeAgentContract?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, freeAgentKey: string) => Promise<LocalSnapshot>;
  cancelLocalFreeAgentContract?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, freeAgentKey: string) => Promise<LocalSnapshot>;
  renewLocalPlayer?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, selectionKey: number, weeklyWageMinorUnits: number, years: number, signingFeeMinorUnits: number) => Promise<LocalSnapshot>;
  releaseLocalPlayer?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, selectionKey: number) => Promise<LocalSnapshot>;
  reallocateLocalWageBudget?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number) => Promise<LocalSnapshot>;
  allocateLocalBudget?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, allocationDirection: "transfer-to-wage" | "wage-to-transfer", weeklyWageMinorUnits: number) => Promise<LocalSnapshot>;
  addLocalTrialist?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, position: string, trialMatches: number) => Promise<LocalSnapshot>;
  setLocalDevelopmentPlan?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, selectionKey: number, position: string, minutesGoal: number) => Promise<LocalSnapshot>;
  advanceLocalUnemployedWeek?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number) => Promise<LocalSnapshot>;
  acknowledgeLocalAppointment?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, appointmentID: string) => Promise<LocalSnapshot>;
  setLocalJobInterest?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, consideringMoves: boolean) => Promise<LocalSnapshot>;
  applyLocalJob?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, clubName: string) => Promise<LocalSnapshot>;
  respondLocalJobOffer?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, offerID: string, accept: boolean) => Promise<LocalSnapshot>;
  respondLocalApproach?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, approachID: string, accept: boolean) => Promise<LocalSnapshot>;
  requestLocalStadium?: (origin: LocalOrigin, careerID: CareerID, expectedAccountRevision: number, capacity: number) => Promise<LocalSnapshot>;
  setLocalLiveFormation?: (origin:LocalOrigin,careerID:CareerID,expectedAccountRevision:number,fixtureIndex:number,minute:number,formation:string,lineup:number[],tactics:TeamTactics)=>Promise<LocalSnapshot>;
  makeLocalLiveSubstitution?: (origin:LocalOrigin,careerID:CareerID,expectedAccountRevision:number,fixtureIndex:number,minute:number,formation:string,lineup:number[],tactics:TeamTactics,outgoingPlayerKey:number,incomingPlayerKey:number)=>Promise<LocalSnapshot>;
};
export function localDraftStorage(storage: Storage, scope?: string) {
  const prefix = scope ? `local-${scope}:` : undefined;
  return {
    getItem: (key: string) => (prefix ? storage.getItem(prefix + key) : null),
    setItem: (key: string, value: string) => {
      if (prefix) storage.setItem(prefix + key, value);
    },
    removeItem: (key: string) => {
      if (prefix) storage.removeItem(prefix + key);
    },
  };
}
