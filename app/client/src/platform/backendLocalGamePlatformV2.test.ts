import { beforeAll, describe, expect, it, vi } from "vitest";
import { readFileSync } from "node:fs";
import { createHash } from "node:crypto";
import { backendLocalBridge, createBackendLocalGamePlatform, decodeBackendLocalLibrary } from "./backendLocalGamePlatform";
import { decodeBackendLocalSnapshot, decodeBackendLocalAdvice, validateBackendLocalSelection, type CareerID, type LocalSelection } from "./localGamePlatform";

type Stage = { id: string; reply: any };
let stages: Stage[];
const id = "20000000-0000-4000-8000-000000000001" as CareerID;
const origin = { expectedNativeAccountEpoch: "qa064-account", expectedViewEpoch: "qa064-document" };
const pending = (p: unknown) => p === null;
// Test-only schema adaptation for the genuine pre-069..075 capture. False/null asserts no new native
// evidence; the next heavy native064 regeneration must replace this historical compatibility shim.
const postCaptureCapabilities = ["listPlayer","withdrawListing","shortlistPlayer","removeShortlistPlayer","acceptIncomingOffer","rejectIncomingOffer","moveToReserves","moveToMainSquad","bidPlayer","offerTransferContract","reopenTransferContract","cancelTransferContract","negotiateFreeAgent","offerFreeAgentContract","reopenFreeAgentContract","cancelFreeAgentContract","renewPlayer","releasePlayer","reallocateWageBudget","allocateBudget","addTrialist","setDevelopmentPlan","advanceUnemployedWeek","acknowledgeAppointment","setJobInterest","applyJob","respondJobOffer","respondApproach","requestStadium","setLiveFormation","makeLiveSubstitution"];
function stage(name: string): any {
  const found = stages.find(s => s.id === name); if (!found) throw new Error(`Missing genuine native064 stage ${name}`);
  const reply = structuredClone(found.reply), value = reply.value;
  if (reply.kind === "snapshot" && value?.schemaVersion === 2) {
    for (const key of postCaptureCapabilities) value.capabilities[key] ??= false;
    value.liveManagement = null;
  }
  return reply;
}
function inflate(capture: any): Stage[] {
  expect(typeof capture.fragments).toBe("object");
  return capture.stages.map((row: any) => {
    if (!row.reply.valueRefs) return row;
    const value = Object.fromEntries(Object.entries(row.reply.valueRefs).map(([key, hash]) => {
      expect(hash).toMatch(/^[0-9a-f]{64}$/); expect(capture.fragments).toHaveProperty(hash as string);
      return [key, capture.fragments[hash as string]];
    }));
    return { id: row.id, reply: { kind: row.reply.kind, value } };
  });
}
function transport(...names: string[]) {
  const request = vi.fn(async (_message: Record<string, unknown>) => { const name = names.shift(); if (!name) throw new Error("Unexpected dispatch"); return stage(name); });
  return { request, api: createBackendLocalGamePlatform({ version: 2, request }) };
}
beforeAll(() => {
  const bytes = readFileSync(new URL("../../e2e/fixtures/backend-managed064-public.json", import.meta.url));
  const provenance = JSON.parse(readFileSync(new URL("../../e2e/fixtures/backend-managed064-provenance.json", import.meta.url), "utf8"));
  expect(bytes.length).toBeLessThanOrEqual(32 * 1024 * 1024);
  expect(createHash("sha256").update(bytes).digest("hex")).toBe(provenance.fixture_sha256);
  expect(provenance.fixture_bytes).toBe(bytes.length);
  expect(provenance.private_world_exported).toBe(false); expect(provenance.PHP_comparison).toBe(false);
  expect(provenance.owned_final_or_neutral_acceptance).toBe(false);
  const fixture = JSON.parse(bytes.toString()); expect(fixture.format).toBe("frontend064-native-public-v2"); stages = inflate(fixture);
});

describe("strict actual schema2 public envelopes", () => {
  it("decodes genuine Library, cap39 phase snapshots and advice", () => {
    expect(decodeBackendLocalLibrary(stage("current-library").value, 2).schemaVersion).toBe(2);
    for (const name of ["office", "match", "weekly", "ack", "offers-reviewed", "original-finished"]) {
      const value = decodeBackendLocalSnapshot(stage(name).value, pending);
      expect(value.schemaVersion).toBe(2); expect(Object.keys(value.capabilities)).toHaveLength(48);
      expect(value.capabilities.playFirstFriendly).toBe(false); expect(value.capabilities.playNextFriendly).toBe(false);
    }
    const advice = decodeBackendLocalAdvice(stage("advice").value);
    expect(advice.careerID).toBe(id); expect(advice.selection.starting).toHaveLength(11);
  });
  it.each(["missing-cap", "extra-cap", "numeric-cap", "schema1", "missing-presentation", "bad-weekly"])("refuses malformed-present %s", kind => {
    const x = stage(kind === "bad-weekly" ? "weekly" : "match").value;
    if (kind === "missing-cap") delete x.capabilities.playMatch;
    if (kind === "extra-cap") x.capabilities.fake = false;
    if (kind === "numeric-cap") x.capabilities.playMatch = 1;
    if (kind === "schema1") x.schemaVersion = 1;
    if (kind === "missing-presentation") x.presentation = null;
    if (kind === "bad-weekly") x.weekly = null;
    expect(() => decodeBackendLocalSnapshot(x, pending)).toThrow();
  });
  it("does not accept arbitrary advice envelope keys or selection duplicates", () => {
    const advice = stage("advice").value; advice.credits = { balance: 500, unlimited: false };
    expect(() => decodeBackendLocalAdvice(advice)).toThrow();
    const duplicate = stage("advice").value; duplicate.selection.bench = [duplicate.selection.starting[0]];
    expect(() => decodeBackendLocalAdvice(duplicate)).toThrow();
  });
  it("neutral structural input differs from managed XI, without fabricating owned neutral success", () => {
    const selection = stage("advice").value.selection as LocalSelection;
    const neutral = { ...selection, starting: [], bench: [], individual_tactics: {}, planned_substitutions: [] };
    expect(validateBackendLocalSelection(neutral, false).starting).toEqual([]);
    expect(() => validateBackendLocalSelection(neutral, true)).toThrow();
    expect(() => validateBackendLocalSelection({ ...neutral, user_controlled: false }, false)).toThrow();
  });
  it("recognizes only closed bridge versions", () => {
    expect(backendLocalBridge({ version: 2, request: vi.fn() })).not.toBeNull();
    expect(backendLocalBridge({ version: 3, request: vi.fn() })).toBeNull();
  });
});

describe("actual v2 adapter phases and uncertainty", () => {
  it("dispatches advice and general match rather than old first-friendly action", async () => {
    const { api, request } = transport("office", "advice", "match", "weekly", "ack", "offers-reviewed");
    const office = await api.resumeLocalCareer(origin);
    if (!("career" in office)) throw new Error("Expected real Office");
    const advice = await api.localTeamAdvice(origin, id, office.accountRevision, stage("advice").value.selection.formation);
    const match = await api.playLocalMatch!(origin, id, office.accountRevision, -4, advice.selection, "instant");
    const weekly = await api.processLocalWeekly(origin, id, match.accountRevision);
    const ack = await api.acknowledgeLocalWeekly(origin, id, weekly.accountRevision);
    await api.keepLocalOffersOpen(origin, id, ack.accountRevision);
    expect(request.mock.calls.map(c => c[0].action)).toEqual(["resumeLocalCareer", "localTeamAdvice", "playLocalMatch", "processLocalWeekly", "acknowledgeLocalWeekly", "keepLocalOffersOpen"]);
    expect(request.mock.calls[2][0]).toMatchObject({ fixtureIndex: -4, playbackMode: "instant", selection: advice.selection });
    for (const [message] of request.mock.calls) for (const key of ["source_match", "source_weekly", "operationID", "seed", "world"]) expect(message).not.toHaveProperty(key);
  });
  it("dispatches the closed named-save action and explains archive-safe retirement refusal", async () => {
    let calls = 0;
    const request = vi.fn(async (_message: Record<string, unknown>) => ++calls <= 2 ? stage("office") : { kind: "rejectedBeforeAcceptance", error: { code: "retainedArchive", disposition: "rejectedBeforeAcceptance" } });
    const api = createBackendLocalGamePlatform({ version: 2, request });
    const office = await api.resumeLocalCareer(origin);
    if (!("career" in office)) throw new Error("Expected real Office");
    await api.saveLocalNamedSlot!(origin, id, office.accountRevision, "Cup final");
    await expect(api.deleteLocalCareer!(origin, id, office.accountRevision)).rejects.toMatchObject({ code: "retainedArchive", message: expect.stringContaining("retained archives") });
    expect(request.mock.calls.map(([message]) => message.action)).toEqual(["resumeLocalCareer", "saveLocalNamedSlot", "deleteLocalCareer"]);
    expect(request.mock.calls[1][0]).toMatchObject({ careerID: id, slotName: "Cup final" });
  });
  it("managed empty XI fails before dispatch and old wrapper stays unavailable", async () => {
    const { api, request } = transport("office"); const office = await api.resumeLocalCareer(origin);
    const empty = { ...stage("advice").value.selection, starting: [], bench: [], individual_tactics: {}, planned_substitutions: [] };
    let selectionError: unknown; try { api.playLocalMatch!(origin, id, office.accountRevision, -4, empty, "instant"); } catch (error) { selectionError = error; }
    expect(selectionError).toMatchObject({ code: "invalidSelection", disposition: "rejectedBeforeAcceptance" });
    await expect(api.playLocalFirstFriendly(origin, id, office.accountRevision, empty, "instant")).rejects.toMatchObject({ code: "unsupportedProgression" });
    expect(request).toHaveBeenCalledTimes(1);
  });
  it("unknown write survives read and blocks replacement until explicit original Finish", async () => {
    const { api, request } = transport("office", "save-unknown", "original-pending-library", "original-finished");
    const office = await api.resumeLocalCareer(origin);
    await expect(api.saveLocalCareer(origin, id, office.accountRevision)).rejects.toMatchObject({ disposition: "outcomeUnknown" });
    const library = await api.localLibrary(origin); expect(library.pendingAction?.action).toBe("nativeUncertain");
    await expect(api.keepLocalOffersOpen(origin, id, library.accountRevision)).rejects.toMatchObject({ code: "pendingAction" });
    const finished = await api.finishLocalPendingAction(origin, library.accountRevision); expect(finished.pendingAction).toBeNull();
    expect(request.mock.calls.map(c => c[0].action)).toEqual(["resumeLocalCareer", "saveLocalCareer", "localLibrary", "finishLocalPendingAction"]);
    expect(request.mock.calls[3][0]).not.toHaveProperty("careerID");
  });
  it("a malformed mutation result is unknown, never a successful fallback", async () => {
    let calls = 0;
    const request = vi.fn(async () => ++calls === 1 ? stage("office") : { kind: "snapshot", value: { schemaVersion: 2 } });
    const api = createBackendLocalGamePlatform({ version: 2, request }); const office = await api.resumeLocalCareer(origin);
    await expect(api.processLocalWeekly(origin, id, office.accountRevision)).rejects.toMatchObject({ disposition: "outcomeUnknown" });
    await expect(api.saveLocalCareer(origin, id, office.accountRevision)).rejects.toMatchObject({ code: "pendingAction" });
    expect(request).toHaveBeenCalledTimes(2);
  });
  it("late foreign epoch invalidates instead of installing a changed document", async () => {
    const invalid = vi.fn(); const request = vi.fn(async () => { const r = stage("office"); r.value.viewEpoch = "foreign"; return r; });
    const api = createBackendLocalGamePlatform({ version: 2, request }, invalid);
    await expect(api.resumeLocalCareer(origin)).rejects.toMatchObject({ disposition: "contextInvalid" });
    expect(invalid).toHaveBeenCalledOnce(); await expect(api.localLibrary(origin)).rejects.toMatchObject({ disposition: "contextInvalid" });
    expect(request).toHaveBeenCalledOnce();
  });
  it("one in-flight advice prevents parallel mutation without a second request", async () => {
    let resolve!: (v: unknown) => void;
    const request = vi.fn((_message: Record<string, unknown>) => new Promise<unknown>(r => { resolve = r; }));
    const api = createBackendLocalGamePlatform({ version: 2, request }); const active = api.localLibrary();
    await expect(api.processLocalWeekly(origin, id, 3)).rejects.toMatchObject({ code: "busy" });
    resolve(stage("current-library")); await active; expect(request).toHaveBeenCalledOnce();
  });
});
