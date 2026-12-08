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
  "../../e2e/fixtures/local-controller-public.json",
  import.meta.url,
);
const provenanceURL = new URL(
  "../../e2e/fixtures/local-controller-public.provenance.json",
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
  capture = JSON.parse(bytes.toString());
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
  it("actual uncertain Save reconciles to canonical same-view pending Library", async () => {
    const initial = stage("paid-load-origin-current-library"),
      snapshot = decodeLocalSnapshot(
        stage("post-load-free-reconciliation").value,
      );
    const request = vi
      .fn()
      .mockResolvedValueOnce(initial)
      .mockResolvedValueOnce(stage("post-load-free-reconciliation"))
      .mockResolvedValueOnce(stage("actual-uncertain-staged-save"))
      .mockResolvedValueOnce(stage("same-view-original-save-pending-library"));
    const api = createLocalGamePlatform({ request }),
      library = await api.localLibrary(),
      origin = localOrigin(library);
    await api.resumeLocalCareer(origin);
    await expect(
      api.saveLocalCareer(origin, snapshot.career.id, snapshot.accountRevision),
    ).rejects.toMatchObject({ disposition: "outcomeUnknown" });
    const pending = await api.resumeLocalCareer(origin);
    expect("currentCareerID" in pending).toBe(true);
    expect(pending.pendingAction?.action).toBe("saveLocalCareer");
    expect(pending.capabilities.currentSave).toBe(false);
  });
  it.each(["save", "create"] as const)(
    "actual fresh-context pending %s requires explicit original Finish",
    async (kind) => {
      const initialID =
        kind === "save"
          ? "original-save-pending-library"
          : "original-create-pending-library";
      const resultID =
        kind === "save"
          ? "fresh-controller-original-save-recovered"
          : "original-create-explicit-recovery";
      const request = vi
        .fn()
        .mockResolvedValueOnce(stage(initialID))
        .mockResolvedValueOnce(stage(resultID));
      const api = createLocalGamePlatform({ request }),
        pending = await api.localLibrary();
      expect(request).toHaveBeenCalledTimes(1);
      expect(pending.capabilities.finishPending).toBe(true);
      const result = await api.finishLocalPendingAction(
        localOrigin(pending),
        pending.accountRevision,
      );
      expect(result.credits.balance).toBe(499);
      expect(request.mock.calls[1][0]).toEqual({
        action: "finishLocalPendingAction",
        ...localOrigin(pending),
        expectedAccountRevision: pending.accountRevision,
      });
    },
  );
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

it("retains actual derived renewal rejection and later explicit agreement outcomes", () => {
  const rejected = decodeLocalSnapshot(
    stage("actual-derived-renewal-rejected").value,
  );
  const agreed = decodeLocalSnapshot(
    stage("actual-derived-renewal-agreed").value,
  );
  expect(rejected.economy.finance.last_contract_outcome?.status).toBe(
    "rejected",
  );
  expect(agreed.economy.finance.last_contract_outcome?.status).toBe("agreed");
  expect(agreed.accountRevision).toBeGreaterThan(rejected.accountRevision);
  expect(
    agreed.economy.finance.last_contract_outcome?.agreed_contract_games,
  ).toBe(104);
});
