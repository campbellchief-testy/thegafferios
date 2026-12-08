import navigation from "../../e2e/fixtures/native-navigation-public.json";
import navigationProvenance from "../../e2e/fixtures/native-navigation-public.provenance.json";
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { describe, expect, it, vi } from "vitest";
import {
  createNativeFirstFriendly,
  type FirstFriendlySelection,
} from "./nativeFirstFriendly";
import { defaultTeamTactics } from "../game/teamTactics";
import type { NativeStatus } from "./nativeReadSession";
import publicFixture from "../../e2e/fixtures/native-match-public.json";
import fixtureProvenance from "../../e2e/fixtures/native-match-public.provenance.json";
const originalReport = publicFixture.report;

const owner: NativeStatus = {
  account: { id: 1, email: null, role: "player", account_state: "active" },
  epoch: 3,
  uncertainAuthentication: false,
  domainWritesEnabled: false,
};
const empty = {
  accountID: 1,
  epoch: 3,
  careerID: 7,
  phase: "empty",
  reason: null,
  canCheckReceipt: false,
  canContinue: false,
  canResume: false,
};
const pending = { ...empty, phase: "unknown", canCheckReceipt: true };
const checked = {
  ...pending,
  canContinue: true,
  confirmationID: "A".repeat(43),
};
const confirmed = { ...empty, phase: "confirmed", canResume: true };
const selection: FirstFriendlySelection = {
  expected_version: 4,
  starting: Array.from({ length: 11 }, (_, i) => i),
  bench: [11, 12, 13, 14, 15],
  formation: "4-4-2-standard",
  tactics: { ...defaultTeamTactics },
  individual_tactics: {},
  playback_mode: "full",
};
const summary = {
  fixture_index: -4,
  fixture_date: "2026-12-08",
  competition: "Pre-season friendly",
  competition_round: 1,
  home_club: "Fixture FC",
  away_club: "Wolves",
  home_goals: 2,
  away_goals: 1,
  penalties: null,
  timeline: [{ action_id: "A001", minute: 7, commentary: "The opening goal." }],
};
function fixture() {
  let state = structuredClone(owner);
  let reply: unknown = empty;
  const request = vi.fn(async (_message: Record<string, unknown>) => reply);
  const port = createNativeFirstFriendly(
    { version: 1, request },
    async () => state,
    owner,
  );
  return {
    port,
    request,
    reply: (x: unknown) => {
      reply = x;
    },
    context: (x: NativeStatus) => {
      state = x;
    },
  };
}

describe("native first friendly exact action boundary", () => {
  it("constructs without dispatch and sends only frozen exact keys without UUID/fixture/URL", async () => {
    const f = fixture();
    expect(f.request).not.toHaveBeenCalled();
    await f.port.status(7);
    f.reply(pending);
    await f.port.begin(7, selection);
    f.reply(checked);
    await f.port.check(7);
    f.reply(confirmed);
    await f.port.confirm(7);
    f.reply({
      ...confirmed,
      result: { presentation: "compact", resultingVersion: 5, summary },
    });
    await f.port.resume(7);
    expect(f.request.mock.calls.map(([x]) => x)).toEqual([
      { action: "careerMatchStatus", accountID: 1, epoch: 3, careerID: 7 },
      {
        action: "beginFirstFriendly",
        accountID: 1,
        epoch: 3,
        careerID: 7,
        ...selection,
      },
      { action: "checkMatchReceipt", accountID: 1, epoch: 3, careerID: 7 },
      {
        action: "confirmMatchReceipt",
        accountID: 1,
        epoch: 3,
        careerID: 7,
        confirmationID: "A".repeat(43),
      },
      {
        action: "resumeMatchWithoutSubmission",
        accountID: 1,
        epoch: 3,
        careerID: 7,
      },
    ]);
  });
  it("direct confirmed begin does not implicitly dispatch a resume or another action", async () => {
    const f = fixture();
    f.reply(confirmed);
    await expect(f.port.begin(7, selection)).resolves.toEqual(confirmed);
    expect(f.request).toHaveBeenCalledTimes(1);
  });
  it.each([
    ["beginNext", "beginNextFriendly"],
    ["beginThird", "beginThirdFriendly"],
    ["beginFourth", "beginFourthFriendly"],
  ] as const)(
    "sends the explicit %s literal with the same exact selection boundary",
    async (method, literal) => {
      const f = fixture();
      f.reply(confirmed);
      await expect(f.port[method](7, selection)).resolves.toEqual(confirmed);
      expect(f.request.mock.calls.map(([message]) => message)).toEqual([
        {
          action: literal,
          accountID: 1,
          epoch: 3,
          careerID: 7,
          ...selection,
        },
      ]);
    },
  );
  it.each(["begin", "beginNext", "beginThird", "beginFourth"] as const)(
    "shares pending admission when %s starts first",
    async (method) => {
      const f = fixture();
      f.reply(pending);
      const first = f.port[method](7, selection);
      await expect(
        f.port[method === "begin" ? "beginNext" : "begin"](7, selection),
      ).rejects.toMatchObject({ status: 409 });
      await first;
      expect(f.request).toHaveBeenCalledTimes(1);
    },
  );
  it.each(["beginNext", "beginThird", "beginFourth"] as const)(
    "gives %s selection the existing begin budget rather than a status budget",
    async (method) => {
      const f = fixture();
      f.reply(confirmed);
      const value = {
        ...selection,
        individual_tactics: Object.fromEntries(
          [...selection.starting, ...selection.bench].map((key) => [
            key,
            { ...defaultTeamTactics },
          ]),
        ),
      };
      expect(
        new TextEncoder().encode(JSON.stringify(value)).length,
      ).toBeGreaterThan(2048);
      await f.port[method](7, value);
      expect(f.request).toHaveBeenCalledTimes(1);
    },
  );
  it.each(["beginNext", "beginThird", "beginFourth"] as const)(
    "rejects an oversized %s message before dispatch",
    async (method) => {
      const f = fixture();
      const value = {
        ...selection,
        individual_tactics: Object.fromEntries(
          Array.from({ length: 200 }, (_, key) => [
            key,
            { ...defaultTeamTactics },
          ]),
        ),
      };
      await expect(f.port[method](7, value)).rejects.toMatchObject({
        status: 502,
      });
      expect(f.request).not.toHaveBeenCalled();
    },
  );
  it("prevents double begin dispatch", async () => {
    const f = fixture();
    f.reply(pending);
    const first = f.port.begin(7, selection);
    await expect(f.port.begin(7, selection)).rejects.toMatchObject({
      status: 409,
    });
    await first;
    expect(f.request).toHaveBeenCalledTimes(1);
  });
  it.each([
    { ...selection, operation_id: "forbidden" },
    { ...selection, fixture_index: -4 },
    { ...selection, url: "/mutate" },
    { ...selection, starting: [true, ...selection.starting.slice(1)] },
    { ...selection, starting: [0, ...selection.starting.slice(1, 10), 0] },
    { ...selection, bench: [0] },
    { ...selection, bench: [11, 12, 13, 14, 15, 16] },
    { ...selection, expected_version: 1.5 },
    { ...selection, expected_version: Number.MAX_SAFE_INTEGER + 1 },
    { ...selection, formation: "invented" },
    { ...selection, playback_mode: "critical" },
    { ...selection, tactics: { ...defaultTeamTactics, passing: "invalid" } },
    { ...selection, individual_tactics: { "01": { passing: "short-passes" } } },
    { ...selection, individual_tactics: { "1": { role: "admin" } } },
    {
      ...selection,
      planned_substitutions: [
        { outgoing_player_key: 1, incoming_player_key: 11, earliest_minute: 0 },
      ],
    },
  ])("rejects invalid caller selection %# before dispatch", async (bad) => {
    const f = fixture();
    await expect(
      f.port.begin(7, bad as FirstFriendlySelection),
    ).rejects.toMatchObject({ status: 502 });
    expect(f.request).not.toHaveBeenCalled();
    await expect(
      f.port.beginNext(7, bad as FirstFriendlySelection),
    ).rejects.toMatchObject({ status: 502 });
    expect(f.request).not.toHaveBeenCalled();
    await expect(
      f.port.beginThird(7, bad as FirstFriendlySelection),
    ).rejects.toMatchObject({ status: 502 });
    await expect(
      f.port.beginFourth(7, bad as FirstFriendlySelection),
    ).rejects.toMatchObject({ status: 502 });
    expect(f.request).not.toHaveBeenCalled();
  });
  it("preserves personal and planned order without JS normalization", async () => {
    const f = fixture();
    f.reply(pending);
    const value = {
      ...selection,
      individual_tactics: { "8": { passing: "long-passes" } },
      planned_substitutions: [
        {
          outgoing_player_key: 8,
          incoming_player_key: 12,
          earliest_minute: 70,
        },
        {
          outgoing_player_key: 3,
          incoming_player_key: 11,
          earliest_minute: 50,
        },
      ],
    };
    await f.port.begin(7, value);
    expect(f.request.mock.calls[0][0]).toMatchObject(value);
  });
  it("invalidates previous confirmation after any newer failed observation", async () => {
    const f = fixture();
    f.reply(checked);
    await f.port.check(7);
    f.reply({ ...checked, receipt: {} });
    await expect(f.port.check(7)).rejects.toMatchObject({ status: 502 });
    await expect(f.port.confirm(7)).rejects.toMatchObject({ status: 409 });
  });
  it("acknowledges only the current one-use observation", async () => {
    const f = fixture();
    await expect(f.port.confirm(7)).rejects.toMatchObject({ status: 409 });
    f.reply(checked);
    await f.port.check(7);
    f.reply(confirmed);
    await f.port.confirm(7);
    await expect(f.port.confirm(7)).rejects.toMatchObject({ status: 409 });
  });
  it.each([
    { ...pending, canResume: true },
    { ...confirmed, canCheckReceipt: true },
    { ...checked, phase: "prepared" },
    { ...empty, result: {} },
    { ...empty, reason: "raw body with private text" },
    { ...empty, epoch: 4 },
    { ...empty, accountID: 2 },
    { ...empty, careerID: 8 },
  ])("fails closed for malformed status %#", async (reply) => {
    const f = fixture();
    f.reply(reply);
    await expect(f.port.status(7)).rejects.toMatchObject({ status: 502 });
  });
  it.each(["begin", "beginNext", "beginThird", "beginFourth"] as const)(
    "discards same-account epoch changes after %s dispatch and before later action",
    async (method) => {
      const f = fixture();
      f.request.mockImplementationOnce(async () => {
        f.context({ ...owner, epoch: 4 });
        return confirmed;
      });
      await expect(f.port[method](7, selection)).rejects.toMatchObject({
        status: 409,
      });
      await expect(f.port.resume(7)).rejects.toMatchObject({ status: 409 });
      expect(f.request).toHaveBeenCalledTimes(1);
    },
  );
  it.each(["begin", "beginNext", "beginThird", "beginFourth"] as const)(
    "does not translate %s native errors into empty/success or retry",
    async (method) => {
      const f = fixture();
      f.request.mockRejectedValueOnce(new Error("private body"));
      await expect(f.port[method](7, selection)).rejects.toMatchObject({
        status: 503,
      });
      expect(f.request).toHaveBeenCalledTimes(1);
    },
  );
});

describe("full original report versus compact saved summary", () => {
  it.each([
    [-3, 2],
    [-2, 3],
    [-1, 4],
  ])(
    "accepts a correlated %s/round%s full presentation without changing its report object (synthetic codec case)",
    async (fixture_index, competition_round) => {
      const f = fixture();
      const match = {
        ...originalReport,
        fixture_index,
        competition_round,
      };
      f.reply({
        ...confirmed,
        result: { presentation: "full", resultingVersion: 8, match },
      });
      const value = await f.port.resume(7);
      expect(value.presentation).toBe("full");
      if (value.presentation === "full") expect(value.match).toBe(match);
    },
  );
  it.each([
    [-3, 2],
    [-2, 3],
    [-1, 4],
  ])(
    "accepts a correlated %s/round%s compact presentation without fabricating a replay (synthetic codec case)",
    async (fixture_index, competition_round) => {
      const f = fixture();
      const value = { ...summary, fixture_index, competition_round };
      f.reply({
        ...confirmed,
        result: {
          presentation: "compact",
          resultingVersion: 8,
          summary: value,
        },
      });
      await expect(f.port.resume(7)).resolves.toEqual({
        presentation: "compact",
        resultingVersion: 8,
        summary: value,
      });
    },
  );
  it("returns the existing original report data without rebuilding its renderer input", async () => {
    const f = fixture();
    const match = { ...originalReport, fixture_index: -4 };
    f.reply({
      ...confirmed,
      result: { presentation: "full", resultingVersion: 5, match },
    });
    await expect(f.port.resume(7)).resolves.toEqual({
      presentation: "full",
      resultingVersion: 5,
      match,
    });
  });
  it("keeps compact commentary separate from a MatchReport", async () => {
    const f = fixture();
    f.reply({
      ...confirmed,
      result: { presentation: "compact", resultingVersion: 5, summary },
    });
    const result = await f.port.resume(7);
    expect(result).toEqual({
      presentation: "compact",
      resultingVersion: 5,
      summary,
    });
    expect(result).not.toHaveProperty("match");
  });
  it.each([
    { ...summary, fixture_index: -3 },
    { ...summary, competition_round: 2 },
    { ...summary, fixture_index: -2, competition_round: 1 },
    { ...summary, fixture_index: -2, competition_round: 2 },
    { ...summary, fixture_index: -2, competition_round: true },
    { ...summary, fixture_index: -1, competition_round: 1 },
    { ...summary, fixture_index: -1, competition_round: 2 },
    { ...summary, fixture_index: -1, competition_round: 3 },
    { ...summary, fixture_index: -1, competition_round: true },
    { ...summary, fixture_index: 0, competition_round: 1 },
    { ...summary, fixture_index: -3, competition_round: true },
    { ...summary, fixture_date: "2026-02-30" },
    { ...summary, home_goals: true },
    {
      ...summary,
      timeline: [
        { action_id: "A002", minute: 1, commentary: "Skipped identity" },
      ],
    },
    {
      ...summary,
      timeline: [
        { action_id: "A001", minute: 181, commentary: "Invalid time" },
      ],
    },
    {
      ...summary,
      timeline: [
        { action_id: "A001", minute: 1, commentary: "ok", player_key: 7 },
      ],
    },
    { ...summary, penalties: { home: 4, away: 4, winner: "home" } },
    { ...summary, penalties: { home: 4, away: 3, winner: "away" } },
    { ...summary, receipt: {} },
  ])("rejects malformed saved summary %#", async (value) => {
    const f = fixture();
    f.reply({
      ...confirmed,
      result: { presentation: "compact", resultingVersion: 5, summary: value },
    });
    await expect(f.port.resume(7)).rejects.toMatchObject({ status: 502 });
  });
  it.each([
    { presentation: "compact", resultingVersion: 0, summary },
    {
      presentation: "compact",
      resultingVersion: 5,
      summary,
      match: originalReport,
    },
    { presentation: "full", resultingVersion: 5, match: summary },
    {
      presentation: "full",
      resultingVersion: 5,
      match: { ...originalReport, fixture_index: -3 },
    },
    {
      presentation: "full",
      resultingVersion: 8,
      match: { ...originalReport, fixture_index: -4, competition_round: 2 },
    },
    {
      presentation: "full",
      resultingVersion: 8,
      match: { ...originalReport, fixture_index: -2, competition_round: 1 },
    },
    {
      presentation: "full",
      resultingVersion: 8,
      match: { ...originalReport, fixture_index: -2, competition_round: 2 },
    },
    {
      presentation: "full",
      resultingVersion: 8,
      match: { ...originalReport, fixture_index: -1, competition_round: 3 },
    },
    {
      presentation: "full",
      resultingVersion: 5,
      match: {
        ...originalReport,
        fixture_index: -4,
        timeline: [{ ...originalReport.timeline[0], action_id: "A000" }],
      },
    },
  ])(
    "rejects invalid or fabricated presentation discriminator %#",
    async (value) => {
      const f = fixture();
      f.reply({ ...confirmed, result: value });
      await expect(f.port.resume(7)).rejects.toMatchObject({ status: 502 });
    },
  );
});

describe("controlled public match fixture provenance", () => {
  it("pins exact fixture bytes and preserves real compact commentary against the original report", () => {
    const bytes = readFileSync(
      new URL("../../e2e/fixtures/native-match-public.json", import.meta.url),
    );
    expect(createHash("sha256").update(bytes).digest("hex")).toBe(
      fixtureProvenance.fixture_sha256,
    );
    expect(publicFixture.summary.timeline).toEqual(
      publicFixture.report.timeline.map(
        ({ action_id, minute, commentary }) => ({
          action_id,
          minute,
          commentary,
        }),
      ),
    );
    expect(publicFixture.before["/careers/1"].career.version).toBe(1);
    expect(publicFixture.after["/careers/1"].career.version).toBe(
      publicFixture.resultingVersion,
    );
    expect(publicFixture.selection).not.toHaveProperty("operation_id");
    expect(publicFixture.selection).not.toHaveProperty("fixture_index");
  });
});

describe("actual FIX-J02 supported navigation fixture", () => {
  it("pins initial version2 and preserves the unreviewed transfer inbox while testing kickoff only", () => {
    const data = readFileSync(
      new URL(
        "../../e2e/fixtures/native-navigation-public.json",
        import.meta.url,
      ),
    );
    expect(createHash("sha256").update(data).digest("hex")).toBe(
      navigationProvenance.fixture_sha256,
    );
    expect(navigation.before["/careers/1"].career.version).toBe(2);
    expect(
      navigation.before["/careers/1/economy"].incoming_offers.some(
        (offer) =>
          offer.status === "pending" &&
          !("reviewed" in offer && offer.reviewed),
      ),
    ).toBe(true);
    expect(navigation.before["/me/credits"].balance).toBe(499);
  });
});
