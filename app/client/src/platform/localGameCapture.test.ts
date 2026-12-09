import { beforeAll, describe, expect, it, vi } from "vitest";
import { createHash } from "node:crypto";
import { existsSync, readFileSync } from "node:fs";
import {
  createLocalGamePlatform,
  decodeLocalLibrary,
  decodeLocalSnapshot,
  localOrigin,
  type CareerID,
  type LocalSelection,
  type NextFriendlyIndex,
} from "./localGamePlatform";
type Envelope = {
  kind: "library" | "snapshot" | "advice";
  value: Record<string, unknown>;
};
type Capture = {
  cases: { id: string; reply: Envelope }[];
  semantic_requests: Record<string, Record<string, unknown>>;
};
const fixtureURL = new URL(
  "../../e2e/fixtures/local-controller012-public.json",
  import.meta.url,
);
const provenanceURL = new URL(
  "../../e2e/fixtures/local-controller012-public.provenance.json",
  import.meta.url,
);
let capture: Capture;
const stage = (id: string) => {
  const value = capture.cases.find((item) => item.id === id);
  if (!value) throw new Error(`Actual native stage missing: ${id}`);
  return value.reply;
};
beforeAll(() => {
  if (!existsSync(fixtureURL) || !existsSync(provenanceURL))
    throw new Error(
      "Actual production serializer capture/provenance absent. This positive gate cannot pass from hand-built wrappers.",
    );
  const bytes = readFileSync(fixtureURL),
    provenance = JSON.parse(readFileSync(provenanceURL, "utf8"));
  expect(createHash("sha256").update(bytes).digest("hex")).toBe(
    provenance.fixture_sha256,
  );
  const index = JSON.parse(bytes.toString());
  expect(index.format).toBe("native-r4-capture-index");
  const cases: Capture["cases"] = index.parts.flatMap((part: { file: string; sha256: string; stage_ids: string[] }) => {
    if (!/^local-controller012-public-(round[1-4]|pending-next)\.json$/.test(part.file)) throw new Error("Unapproved fixture part");
    const raw = readFileSync(new URL(`../../e2e/fixtures/${part.file}`, import.meta.url));
    expect(createHash("sha256").update(raw).digest("hex")).toBe(part.sha256);
    const cases: Capture["cases"] = JSON.parse(raw.toString()).cases;
    expect(cases.map((item) => item.id)).toEqual(part.stage_ids);
    return cases;
  });
  expect(new Set(cases.map((item) => item.id)).size).toBe(cases.length);
  capture = { cases, semantic_requests: index.semantic_requests };
});
describe("actual native production envelopes", () => {
  it("strictly decodes every real Library/Snapshot without repairing or filling fields", () => {
    for (const item of capture.cases) {
      if (item.reply.kind === "library")
        expect(decodeLocalLibrary(item.reply.value)).toEqual(item.reply.value);
      if (item.reply.kind === "snapshot")
        expect(decodeLocalSnapshot(item.reply.value)).toEqual(item.reply.value);
    }
  });
  it("preserves real complete first-friendly frames and weekly accounts", () => {
    const played = decodeLocalSnapshot(
      stage("full-first-friendly-presentation").value,
    );
    expect(played.presentation?.kind).toBe("full");
    if (played.presentation?.kind !== "full")
      throw new Error("Actual full report required");
    const report = played.presentation.report;
    expect(
      "frames" in report && Array.isArray(report.frames)
        ? report.frames.length
        : 0,
    ).toBeGreaterThan(100);
    const weekly = decodeLocalSnapshot(
      stage("weekly-accounts-presentation").value,
    );
    expect(weekly.continuation).toBe("weeklyPresentation");
    expect(weekly.weekly).not.toBeNull();
    expect(Object.keys(weekly.weekly!)).toHaveLength(10);
  });
  it.each(["load", "save", "play", "advice", "choice"] as const)(
    "rejects a wrong-career %s reply under otherwise genuine same-epoch capture",
    async (action) => {
      const initial = stage("empty-library-and-setup"),
        created = decodeLocalSnapshot(stage("created-career").value);
      const advice = stage("native-team-advice");
      const wrong = structuredClone(
        action === "advice"
          ? advice
          : action === "choice"
            ? stage("generated-required-choice-1")
            : stage("created-career"),
      );
      // Explicit negative mutation of real output, never a fabricated successful world.
      if (wrong.kind === "advice")
        wrong.value.careerID = "00000000-0000-0000-0000-000000000000";
      else
        (wrong.value.career as Record<string, unknown>).id =
          "00000000-0000-0000-0000-000000000000";
      const request = vi
        .fn()
        .mockResolvedValueOnce(initial)
        .mockResolvedValueOnce(wrong);
      const api = createLocalGamePlatform({ request });
      const library = await api.localLibrary(),
        origin = localOrigin(library);
      const pending =
        action === "load"
          ? api.loadLocalCareer(
              origin,
              library.accountRevision,
              created.career.id,
            )
          : action === "save"
            ? api.saveLocalCareer(
                origin,
                created.career.id,
                created.accountRevision,
              )
            : action === "play"
              ? api.playLocalFirstFriendly(
                  origin,
                  created.career.id,
                  created.accountRevision,
                  advice.value.selection as LocalSelection,
                  "full",
                )
              : action === "choice"
                ? api.releaseLocalTrialist(
                    origin,
                    created.career.id,
                    capture.semantic_requests["generated-required-choice-1"]
                      .expectedAccountRevision as number,
                    capture.semantic_requests["generated-required-choice-1"]
                      .trialistKey as string,
                  )
                : api.localTeamAdvice(
                    origin,
                    created.career.id,
                    created.accountRevision,
                    (advice.value.selection as LocalSelection).formation,
                  );
      const rejected = await pending.then(
        () => false,
        () => true,
      );
      expect(rejected).toBe(true);
      expect(request).toHaveBeenCalledTimes(2);
    },
  );
  it("rejects an actual envelope with a negative changed epoch before exposing another context", async () => {
    const initial = stage("empty-library-and-setup"),
      wrong = structuredClone(stage("created-career"));
    wrong.value.viewEpoch = "negative-old-view";
    const invalid = vi.fn(),
      request = vi
        .fn()
        .mockResolvedValueOnce(initial)
        .mockResolvedValueOnce(wrong);
    const api = createLocalGamePlatform({ request }, invalid),
      library = await api.localLibrary();
    const current = decodeLocalSnapshot(stage("created-career").value);
    await expect(
      api.saveLocalCareer(
        localOrigin(library),
        current.career.id as CareerID,
        current.accountRevision,
      ),
    ).rejects.toMatchObject({ disposition: "contextInvalid" });
    expect(invalid).toHaveBeenCalledTimes(1);
  });
});

describe("actual paid and interrupted native outcomes", () => {
  it("actual uncertain Load blocks resubmission until free499 reconciliation", async () => {
    const initial = stage("paid-load-origin-current-library"),
      current = decodeLocalLibrary(initial.value);
    const request = vi
      .fn()
      .mockResolvedValueOnce(initial)
      .mockResolvedValueOnce(stage("actual-uncertain-paid-load"))
      .mockResolvedValueOnce(stage("post-load-free-reconciliation"));
    const api = createLocalGamePlatform({ request }),
      library = await api.localLibrary(),
      origin = localOrigin(library);
    await expect(
      api.loadLocalCareer(
        origin,
        current.accountRevision,
        current.currentCareerID!,
      ),
    ).rejects.toMatchObject({ disposition: "outcomeUnknown" });
    await expect(
      api.loadLocalCareer(
        origin,
        current.accountRevision,
        current.currentCareerID!,
      ),
    ).rejects.toMatchObject({ disposition: "outcomeUnknown" });
    expect(request).toHaveBeenCalledTimes(2);
    const resumed = await api.resumeLocalCareer(origin);
    expect(resumed.credits.balance).toBe(499);
    expect(request).toHaveBeenCalledTimes(3);
    expect(
      request.mock.calls.filter(
        ([message]) => message.action === "loadLocalCareer",
      ),
    ).toHaveLength(1);
  });
  it("actual separate next uncertainty reconciles to its own500 pending Library", async () => {
    const initial = stage("pending-next-copy-current-library"), snapshot = decodeLocalSnapshot(stage("pending-next-copy-ready-office").value);
    const fields = capture.semantic_requests["next-2-actual-staged-outcome-unknown"];
    const request = vi.fn().mockResolvedValueOnce(initial).mockResolvedValueOnce(stage("pending-next-copy-ready-office")).mockResolvedValueOnce(stage("next-2-actual-staged-outcome-unknown")).mockResolvedValueOnce(stage("next-2-original-pending-library"));
    const api = createLocalGamePlatform({ request }), library = await api.localLibrary(), origin = localOrigin(library);
    await api.resumeLocalCareer(origin);
    await expect(api.playLocalNextFriendly(origin, snapshot.career.id, snapshot.accountRevision, -3, fields.selection as LocalSelection, "full")).rejects.toMatchObject({ disposition: "outcomeUnknown" });
    const pending = await api.resumeLocalCareer(origin);
    expect("currentCareerID" in pending).toBe(true); expect(pending.pendingAction?.action).toBe("playLocalNextFriendly"); expect(pending.credits.balance).toBe(500);
    expect(pending.draftScope).toBe(library.draftScope);
  });
  it("actual new-controller next pending finishes original inputs without charge", async () => {
    const request = vi.fn().mockResolvedValueOnce(stage("next-2-restart-original-pending-library")).mockResolvedValueOnce(stage("next-2-original-pending-recovered-full-report"));
    const api = createLocalGamePlatform({ request }), pending = await api.localLibrary();
    expect(request).toHaveBeenCalledTimes(1); expect(pending.capabilities.finishPending).toBe(true);
    const result = await api.finishLocalPendingAction(localOrigin(pending), pending.accountRevision);
    expect(result.credits.balance).toBe(500); expect(result.continuation).toBe("matchPresentation");
    expect(request.mock.calls[1][0]).toEqual({ action: "finishLocalPendingAction", ...localOrigin(pending), expectedAccountRevision: pending.accountRevision });
  });
  it("rejects actual healthy-current Library as an inappropriate Resume downgrade", async () => {
    const initial = stage("healthy-current-library"),
      request = vi.fn().mockResolvedValue(initial);
    const api = createLocalGamePlatform({ request }),
      library = await api.localLibrary();
    await expect(
      api.resumeLocalCareer(localOrigin(library)),
    ).rejects.toMatchObject({ disposition: "readUnavailable" });
  });
  it("rejects actual older same-context Library without rewinding the bound revision", async () => {
    const request = vi
      .fn()
      .mockResolvedValueOnce(stage("healthy-current-library"))
      .mockResolvedValueOnce(stage("empty-library-and-setup"));
    const api = createLocalGamePlatform({ request }),
      library = await api.localLibrary();
    await expect(api.localLibrary(localOrigin(library))).rejects.toMatchObject({
      disposition: "readUnavailable",
    });
  });
});

it("retains historical R3 renewal outcomes without relabelling them as R4 publications", () => {
  const historical = JSON.parse(readFileSync(new URL("../../e2e/fixtures/local-controller-public.json", import.meta.url), "utf8"));
  for (const [id, status] of [["actual-derived-renewal-rejected", "rejected"], ["actual-derived-renewal-agreed", "agreed"]]) {
    const value = historical.cases.find((item: { id: string }) => item.id === id).reply.value;
    expect(value.economy.finance.last_contract_outcome.status).toBe(status);
    expect(() => decodeLocalSnapshot(value)).toThrow();
  }
});

describe("genuine R4 next-friendly publications", () => {
  it("carries all three exact next reports with actual away/home alternation", () => {
    const actions = Object.entries(capture.semantic_requests).filter(
      ([id, request]) => request.action === "playLocalNextFriendly" && capture.cases.some((item) => item.id === id && item.reply.kind === "snapshot"),
    );
    expect(
      actions
        .map(([, request]) => request.fixtureIndex)
        .sort((a, b) => Number(a) - Number(b)),
    ).toEqual([-3, -2, -1]);
    for (const [id, request] of actions) {
      const snapshot = decodeLocalSnapshot(stage(id).value);
      expect(snapshot.continuation).toBe("matchPresentation");
      expect(snapshot.weekly).toBeNull();
      expect(snapshot.presentation?.kind).toBe("full");
      if (snapshot.presentation?.kind !== "full")
        throw new Error("Actual full next report required");
      const report = snapshot.presentation.report;
      expect("fixture_index" in report ? report.fixture_index : undefined).toBe(
        request.fixtureIndex,
      );
      expect(report.competition).toBe("Pre-season friendly");
      if (request.fixtureIndex === -3 || request.fixtureIndex === -1)
        expect(report.away_club).toBe(snapshot.career.club_name);
      else expect(report.home_club).toBe(snapshot.career.club_name);
    }
  });
  it.each(["fixture_index", "competition_round", "competition"])(
    "rejects a wrong next %s before publishing state",
    async (field) => {
      const [id, requestFields] =
        Object.entries(capture.semantic_requests).find(
          ([id, request]) => request.action === "playLocalNextFriendly" && capture.cases.some((item) => item.id === id && item.reply.kind === "snapshot"),
        ) ?? [];
      if (!id || !requestFields) throw new Error("Actual next action missing");
      const actual = stage(id),
        wrong = structuredClone(actual);
      const presentation = wrong.value.presentation as {
        kind: string;
        report: Record<string, unknown>;
      };
      expect(presentation.kind).toBe("full");
      presentation.report[field] =
        field === "competition" ? "FA Cup" : field === "fixture_index" ? -4 : 1;
      const library = capture.cases.find(
        (item) =>
          item.reply.kind === "library" &&
          item.reply.value.nativeAccountEpoch ===
            actual.value.nativeAccountEpoch &&
          item.reply.value.viewEpoch === actual.value.viewEpoch &&
          Number(item.reply.value.accountRevision) === Number(requestFields.expectedAccountRevision) && item.reply.value.draftScope === actual.value.draftScope,
      );
      if (!library)
        throw new Error("Genuine matching native bootstrap missing");
      const request = vi
        .fn()
        .mockResolvedValueOnce(library.reply)
        .mockResolvedValueOnce(wrong);
      const api = createLocalGamePlatform({ request }),
        boot = await api.localLibrary();
      const result = await api
        .playLocalNextFriendly(
          localOrigin(boot),
          requestFields.careerID as CareerID,
          requestFields.expectedAccountRevision as number,
          requestFields.fixtureIndex as NextFriendlyIndex,
          requestFields.selection as LocalSelection,
          String(requestFields.playbackMode),
        )
        .then(
          () => null,
          (error: unknown) => error,
        );
      expect(result).toMatchObject({ disposition: "outcomeUnknown" });
      expect(request).toHaveBeenCalledTimes(2);
    },
  );
});


it("saves the genuine final Office for free and resumes only its real restart context", async () => {
  const library = stage("next-4-ready-current-library");
  const office = decodeLocalSnapshot(stage("next-4-required-choice-4").value);
  const saved = stage("all-four-current-save");
  const request = vi.fn().mockResolvedValueOnce(library).mockResolvedValueOnce(saved);
  const api = createLocalGamePlatform({ request });
  const initial = await api.localLibrary();
  const result = await api.saveLocalCareer(localOrigin(initial), office.career.id, office.accountRevision);
  expect(result).toEqual(saved.value);
  expect(result.credits.balance).toBe(499);
  expect(result.continuation).toBe("office");
  expect(request.mock.calls[1][0]).toEqual({ action: "saveLocalCareer", expectedNativeAccountEpoch: office.nativeAccountEpoch, expectedViewEpoch: office.viewEpoch, careerID: office.career.id, expectedAccountRevision: office.accountRevision });
  const restart = stage("all-four-restart-current-library"), resumed = stage("all-four-free-restart");
  const reopenedRequest = vi.fn().mockResolvedValueOnce(restart).mockResolvedValueOnce(resumed);
  const reopened = createLocalGamePlatform({ request: reopenedRequest });
  const current = await reopened.localLibrary();
  expect(current.viewEpoch).not.toBe(office.viewEpoch);
  const final = await reopened.resumeLocalCareer(localOrigin(current));
  expect(final).toEqual(resumed.value);
  if (!("continuation" in final)) throw new Error("Actual healthy restart Snapshot required");
  expect(final.capabilities.playFirstFriendly).toBe(false);
  expect(final.capabilities.playNextFriendly).toBe(false);
  expect(final.credits.balance).toBe(499);
});
