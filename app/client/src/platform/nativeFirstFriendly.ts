import { ApiRequestError } from "../game/apiRequestError";
import { isPlayableMatchReport } from "../game/matchReportRecovery";
import { tacticOptions, type TeamTactics } from "../game/teamTactics";
import type { NativeBridge, NativeStatus } from "./nativeReadSession";

export type FirstFriendlySelection = {
  expected_version: number;
  starting: number[];
  bench: number[];
  formation: string;
  tactics: TeamTactics;
  individual_tactics: Record<string, Partial<TeamTactics>>;
  playback_mode: "full" | "key-actions" | "critical-only" | "instant";
  mentality?: string;
  planned_substitutions?: {
    outgoing_player_key: number;
    incoming_player_key: number;
    earliest_minute: number;
    new_formation?: string;
    new_slot_index?: number;
  }[];
};
export type NativeMatchStatus = {
  accountID: number;
  epoch: number;
  careerID: number | null;
  phase: "empty" | "unknown" | "confirmed" | "unavailable";
  reason: string | null;
  canCheckReceipt: boolean;
  canContinue: boolean;
  canResume: boolean;
  confirmationID?: string;
};
export type CompactMatchSummary = (
  | { fixture_index: -4; competition_round: 1 }
  | { fixture_index: -3; competition_round: 2 }
  | { fixture_index: -2; competition_round: 3 }
  | { fixture_index: -1; competition_round: 4 }
) & {
  fixture_date: string;
  competition: string;
  home_club: string;
  away_club: string;
  home_goals: number;
  away_goals: number;
  penalties: null | { home: number; away: number; winner: "home" | "away" };
  timeline: { action_id: string; minute: number; commentary: string }[];
};
export type NativeMatchResult =
  | {
      presentation: "full";
      resultingVersion: number;
      match: Record<string, unknown>;
    }
  | {
      presentation: "compact";
      resultingVersion: number;
      summary: CompactMatchSummary;
    };
export type NativeFirstFriendly = ReturnType<typeof createNativeFirstFriendly>;
const integer = (x: unknown, min = 0): x is number =>
  Number.isSafeInteger(x) && (x as number) >= min;
const record = (x: unknown): x is Record<string, unknown> =>
  typeof x === "object" && x !== null && !Array.isArray(x);
const exact = (x: Record<string, unknown>, keys: string[]) =>
  Object.keys(x).length === keys.length &&
  Object.keys(x).every((key) => keys.includes(key));
const bytes = (x: unknown) =>
  new TextEncoder().encode(JSON.stringify(x)).length;
const text = (x: unknown): x is string =>
  typeof x === "string" &&
  x.trim().length > 0 &&
  new TextEncoder().encode(x).length <= 4096;
const supportedFriendly = (x: Record<string, unknown>) =>
  (x.fixture_index === -4 && x.competition_round === 1) ||
  (x.fixture_index === -3 && x.competition_round === 2) ||
  (x.fixture_index === -2 && x.competition_round === 3) ||
  (x.fixture_index === -1 && x.competition_round === 4);
const invalid = () =>
  new ApiRequestError(
    502,
    "The saved match could not be verified. No match was resubmitted.",
  );
const changed = () =>
  new ApiRequestError(409, "The native account changed. Reopen the game.");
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
function tactics(x: unknown, sparse: boolean) {
  return (
    record(x) &&
    (sparse || Object.keys(x).length === 7) &&
    Object.entries(x).every(([key, value]) =>
      tacticOptions.some(
        (t) => t.key === key && t.options.some(([option]) => option === value),
      ),
    )
  );
}
export function validateFirstFriendlySelection(x: FirstFriendlySelection) {
  if (!record(x)) throw invalid();
  const required = [
    "expected_version",
    "starting",
    "bench",
    "formation",
    "tactics",
    "individual_tactics",
    "playback_mode",
  ];
  const optional = ["mentality", "planned_substitutions"].filter((key) =>
    Object.hasOwn(x, key),
  );
  if (
    !record(x) ||
    !exact(x, [...required, ...optional]) ||
    !integer(x.expected_version, 1) ||
    !Array.isArray(x.starting) ||
    x.starting.length !== 11 ||
    !Array.isArray(x.bench) ||
    x.bench.length > 5 ||
    ![...x.starting, ...x.bench].every((key) => integer(key)) ||
    new Set([...x.starting, ...x.bench]).size !==
      x.starting.length + x.bench.length ||
    !formations.includes(x.formation) ||
    !tactics(x.tactics, false) ||
    !record(x.individual_tactics) ||
    !Object.entries(x.individual_tactics).every(
      ([key, value]) =>
        /^(0|[1-9]\d*)$/.test(key) &&
        integer(Number(key)) &&
        tactics(value, true),
    ) ||
    !["full", "key-actions", "critical-only", "instant"].includes(
      x.playback_mode,
    ) ||
    (x.mentality !== undefined &&
      !["defensive", "cautious", "balanced", "attacking", "all-out"].includes(
        x.mentality,
      ))
  )
    throw invalid();
  if (x.planned_substitutions !== undefined) {
    if (
      !Array.isArray(x.planned_substitutions) ||
      x.planned_substitutions.length > 3 ||
      !x.planned_substitutions.every(
        (p) =>
          record(p) &&
          exact(p, [
            "outgoing_player_key",
            "incoming_player_key",
            "earliest_minute",
            ...["new_formation", "new_slot_index"].filter((key) =>
              Object.hasOwn(p, key),
            ),
          ]) &&
          integer(p.outgoing_player_key) &&
          integer(p.incoming_player_key) &&
          p.outgoing_player_key !== p.incoming_player_key &&
          integer(p.earliest_minute, 1) &&
          p.earliest_minute <= 120 &&
          (p.new_formation === undefined ||
            formations.includes(p.new_formation)) &&
          (p.new_slot_index === undefined ||
            (integer(p.new_slot_index) && p.new_slot_index <= 10)),
      )
    )
      throw invalid();
    if (
      new Set(x.planned_substitutions.map((p) => p.outgoing_player_key))
        .size !== x.planned_substitutions.length ||
      new Set(x.planned_substitutions.map((p) => p.incoming_player_key))
        .size !== x.planned_substitutions.length
    )
      throw invalid();
  }
}
function result(x: unknown): NativeMatchResult {
  if (!record(x) || !integer(x.resultingVersion, 1)) throw invalid();
  if (x.presentation === "full") {
    if (
      !exact(x, ["presentation", "resultingVersion", "match"]) ||
      !record(x.match) ||
      bytes(x.match) > 8 * 1024 * 1024 ||
      !isPlayableMatchReport(x.match) ||
      !supportedFriendly(x.match) ||
      !["full", "key-actions", "critical-only", "instant"].includes(
        String(x.match.playback_mode),
      )
    )
      throw invalid();
    const timeline = x.match.timeline as { action_id: string }[];
    const fullTimeline = x.match.playback_mode === "full";
    let previous = 0;
    if (
      timeline.length > 1000 ||
      !timeline.every((action) => {
        const n = Number(action.action_id.slice(1));
        const valid =
          action.action_id === `A${String(n).padStart(3, "0")}` &&
          integer(n, 1) &&
          n <= 1000 &&
          n > previous &&
          (!fullTimeline || n === previous + 1);
        previous = n;
        return valid;
      })
    )
      throw invalid();
    return x as NativeMatchResult;
  }
  if (
    x.presentation !== "compact" ||
    !exact(x, ["presentation", "resultingVersion", "summary"]) ||
    !record(x.summary) ||
    !exact(x.summary, [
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
    bytes(x.summary) > 512 * 1024
  )
    throw invalid();
  const s = x.summary;
  if (
    !supportedFriendly(s) ||
    typeof s.fixture_date !== "string" ||
    !/^\d{4}-\d{2}-\d{2}$/.test(s.fixture_date) ||
    !Number.isFinite(Date.parse(`${s.fixture_date}T00:00:00Z`)) ||
    new Date(`${s.fixture_date}T00:00:00Z`).toISOString().slice(0, 10) !==
      s.fixture_date ||
    ![s.competition, s.home_club, s.away_club].every(text) ||
    !integer(s.home_goals) ||
    !integer(s.away_goals) ||
    !Array.isArray(s.timeline) ||
    s.timeline.length > 1000 ||
    !s.timeline.every(
      (a, index) =>
        record(a) &&
        exact(a, ["action_id", "minute", "commentary"]) &&
        a.action_id === `A${String(index + 1).padStart(3, "0")}` &&
        integer(a.minute) &&
        a.minute <= 180 &&
        text(a.commentary),
    )
  )
    throw invalid();
  if (s.penalties !== null) {
    const p = s.penalties;
    if (
      !record(p) ||
      !exact(p, ["home", "away", "winner"]) ||
      !integer(p.home) ||
      !integer(p.away) ||
      p.home === p.away ||
      p.winner !== (p.home > p.away ? "home" : "away")
    )
      throw invalid();
  }
  return x as NativeMatchResult;
}

export function createNativeFirstFriendly(
  bridge: NativeBridge,
  current: () => Promise<NativeStatus>,
  owner: NativeStatus,
) {
  if (
    !owner.account ||
    !integer(owner.account.id, 1) ||
    !integer(owner.epoch) ||
    owner.uncertainAuthentication
  )
    throw changed();
  const accountID = owner.account.id,
    epoch = owner.epoch;
  let pending = false;
  let confirmation: { careerID: number; id: string } | undefined;
  async function assertCurrent() {
    const now = await current();
    if (
      now.account?.id !== accountID ||
      now.epoch !== epoch ||
      now.uncertainAuthentication
    ) {
      confirmation = undefined;
      throw changed();
    }
  }
  async function action(
    action: string,
    careerID: number,
    extra: Record<string, unknown> = {},
  ) {
    if (!integer(careerID, 1)) throw invalid();
    if (pending)
      throw new ApiRequestError(409, "Wait for the saved match check.");
    pending = true;
    try {
      await assertCurrent();
      const message = { action, accountID, epoch, careerID, ...extra };
      if (
        bytes(message) >
        (action === "beginFirstFriendly" ||
        action === "beginNextFriendly" ||
        action === "beginThirdFriendly" ||
        action === "beginFourthFriendly"
          ? 16 * 1024
          : 2 * 1024)
      )
        throw invalid();
      const raw = await bridge.request(message);
      await assertCurrent();
      if (!record(raw)) throw invalid();
      const keys = [
        "accountID",
        "epoch",
        "careerID",
        "phase",
        "reason",
        "canCheckReceipt",
        "canContinue",
        "canResume",
      ];
      if (action === "checkMatchReceipt" && raw.canContinue === true)
        keys.push("confirmationID");
      if (action === "resumeMatchWithoutSubmission") keys.push("result");
      if (
        !exact(raw, keys) ||
        raw.accountID !== accountID ||
        raw.epoch !== epoch ||
        (raw.careerID !== careerID &&
          !(raw.phase === "unavailable" && raw.careerID === null)) ||
        !["empty", "unknown", "confirmed", "unavailable"].includes(
          String(raw.phase),
        ) ||
        !(
          raw.reason === null ||
          (typeof raw.reason === "string" &&
            /^[a-zA-Z][a-zA-Z0-9_-]{0,79}$/.test(raw.reason))
        ) ||
        typeof raw.canCheckReceipt !== "boolean" ||
        typeof raw.canContinue !== "boolean" ||
        typeof raw.canResume !== "boolean"
      )
        throw invalid();
      if (
        raw.canCheckReceipt !== (raw.phase === "unknown") ||
        raw.canResume !== (raw.phase === "confirmed") ||
        (raw.canContinue &&
          (action !== "checkMatchReceipt" ||
            raw.phase !== "unknown" ||
            typeof raw.confirmationID !== "string" ||
            !/^[A-Za-z0-9_-]{42}[AEIMQUYcgkosw048]$/.test(raw.confirmationID)))
      )
        throw invalid();
      const validated = raw as NativeMatchStatus & {
        result?: NativeMatchResult;
      };
      if (action === "resumeMatchWithoutSubmission") {
        if (raw.phase !== "confirmed") throw invalid();
        validated.result = result(raw.result);
      }
      return validated;
    } catch (error) {
      confirmation = undefined;
      if (error instanceof ApiRequestError) throw error;
      throw new ApiRequestError(
        503,
        "The match action could not be verified. Check saved match before continuing.",
      );
    } finally {
      pending = false;
    }
  }
  return {
    assertCurrent,
    status: (careerID: number) => action("careerMatchStatus", careerID),
    async begin(careerID: number, selection: FirstFriendlySelection) {
      confirmation = undefined;
      validateFirstFriendlySelection(selection);
      return action("beginFirstFriendly", careerID, selection);
    },
    async beginNext(careerID: number, selection: FirstFriendlySelection) {
      confirmation = undefined;
      validateFirstFriendlySelection(selection);
      return action("beginNextFriendly", careerID, selection);
    },
    async beginThird(careerID: number, selection: FirstFriendlySelection) {
      confirmation = undefined;
      validateFirstFriendlySelection(selection);
      return action("beginThirdFriendly", careerID, selection);
    },
    async beginFourth(careerID: number, selection: FirstFriendlySelection) {
      confirmation = undefined;
      validateFirstFriendlySelection(selection);
      return action("beginFourthFriendly", careerID, selection);
    },
    async check(careerID: number) {
      confirmation = undefined;
      const reply = await action("checkMatchReceipt", careerID);
      if (reply.canContinue)
        confirmation = { careerID, id: reply.confirmationID! };
      return reply;
    },
    async confirm(careerID: number) {
      const saved = confirmation;
      confirmation = undefined;
      if (!saved || saved.careerID !== careerID)
        throw new ApiRequestError(
          409,
          "Check saved match again before continuing.",
        );
      return action("confirmMatchReceipt", careerID, {
        confirmationID: saved.id,
      });
    },
    async resume(careerID: number) {
      return (await action("resumeMatchWithoutSubmission", careerID)).result!;
    },
  };
}
