import { beforeAll, describe, expect, it, vi } from "vitest";
import { readFileSync } from "node:fs";
import { createHash } from "node:crypto";
import { backendLocalBridge, createBackendLocalGamePlatform, decodeBackendLocalLibrary, validNamedSaveName } from "./backendLocalGamePlatform";
import { localOrigin, type CareerID, type LocalLibrary } from "./localGamePlatform";

type Stage = { id: string; reply: unknown };
let stages: Stage[];
const id = "20000000-0000-4000-8000-000000000001" as CareerID;
const origin = { expectedNativeAccountEpoch: "qa061-account-epoch", expectedViewEpoch: "qa061-document-epoch" };
function stage(name: string): any { const found = stages.find(s => s.id === name); if (!found) throw new Error(`Missing genuine native061 stage ${name}`); return structuredClone(found.reply); }
function transport(...names: string[]) {
  const request = vi.fn(async (_message: Record<string, unknown>) => { const name = names.shift(); if (!name) throw new Error("Unexpected native dispatch"); return stage(name); });
  return { request, api: createBackendLocalGamePlatform({ request }) };
}
// The genuine native export is mandatory. Never substitute an invented successful wrapper.
beforeAll(() => {
  const bytes = readFileSync(new URL("../../e2e/fixtures/backend-local061-public.json", import.meta.url));
  const provenance = JSON.parse(readFileSync(new URL("../../e2e/fixtures/backend-local061-public.provenance.json", import.meta.url), "utf8"));
  expect(createHash("sha256").update(bytes).digest("hex")).toBe(provenance.fixture_sha256);
  expect(provenance.private_world_exported).toBe(false);
  const value = JSON.parse(bytes.toString()); expect(value.format).toBe("frontend061-native-public-v1"); stages = value.stages;
  expect(new Set(stages.map(s => s.id)).size).toBe(stages.length);
});

describe("independent backend061 boundary", () => {
  it("matches native named-save scalar and UTF-8 limits before dispatch", () => {
    expect(validNamedSaveName("Before cup final")).toBe(true);
    expect(validNamedSaveName("")).toBe(false);
    expect(validNamedSaveName("⚽".repeat(40))).toBe(true);
    expect(validNamedSaveName("⚽".repeat(41))).toBe(false);
    expect(validNamedSaveName("é".repeat(40))).toBe(true);
    expect(validNamedSaveName("😀".repeat(40))).toBe(true);
    expect(validNamedSaveName("a".repeat(40) + "😀".repeat(30))).toBe(false);
  });
  it.each([undefined, null, {}, { version: 3, request: vi.fn() }, { version: 1, request: "wrong" }, { version: 1, request: vi.fn(), extra: true }])("rejects malformed present bridge %#", value => {
    expect(backendLocalBridge(value)).toBeNull();
  });
  it("construction and unwired actions cannot dispatch gameplay or identity", async () => {
    const request = vi.fn(), api = createBackendLocalGamePlatform({ request });
    expect(request).not.toHaveBeenCalled();
    await expect(api.localTeamAdvice(origin, id, 1, "4-4-2-standard")).rejects.toMatchObject({ code: "unsupportedProgression" });
    await expect(api.processLocalWeekly(origin, id, 1)).rejects.toMatchObject({ code: "unsupportedProgression" });
    await expect(api.keepLocalOffersOpen(origin, id, 1)).rejects.toMatchObject({ code: "unsupportedProgression" });
    await expect(api.nativeSignIn()).rejects.toMatchObject({ code: "unsupportedProgression" });
    expect(request).not.toHaveBeenCalled();
  });
  it("decodes genuine empty and required libraries with closed truthful pending families", () => {
    const empty = decodeBackendLocalLibrary(stage("empty-library").value);
    expect(empty.credits.balance).toBe(500); expect(empty.careers).toEqual([]);
    const pending = decodeBackendLocalLibrary(stage("retained-original-paid-load-pending-library").value);
    expect(pending.pendingAction).toEqual({ action: "loadLocalCareer", compatibility: "compatible", canFinish: true });
    const required = decodeBackendLocalLibrary(stage("free-resumed-required-step-library").value);
    expect(required.pendingAction?.action).toMatch(/^required\./); expect(required.capabilities.finishPending).toBe(false);
  });
  it("refuses wrong-key boolean integer pending and capability contradictions", () => {
    const mutate = (change: (v: any) => void) => { const value = stage("empty-library").value; change(value); expect(() => decodeBackendLocalLibrary(value)).toThrow(); };
    mutate(v => { v.extra = true; }); mutate(v => { v.accountRevision = true; }); mutate(v => { v.credits.unlimited = 0; });
    mutate(v => { v.pendingAction = { action: "game.invented", compatibility: "compatible", canFinish: true }; });
    mutate(v => { v.capabilities.deleteCareer = true; });
    const required = stage("free-resumed-required-step-library").value; required.capabilities.finishPending = true;
    expect(() => decodeBackendLocalLibrary(required)).toThrow();
  });
  it("maps genuine library and create without native-selected context replacements", async () => {
    const { api, request } = transport("empty-library", "created-office-snapshot");
    const library = await api.localLibrary(), o = localOrigin(library);
    const country = library.setup.countryOptions.find(c => c.label === "England")!;
    const snapshot = await api.createLocalCareer(o, { expectedAccountRevision: library.accountRevision, careerName: "QA061 Career", clubOptionID: "custom", countryOptionID: country.optionID, customClubName: "QA061 Native Club" });
    expect(snapshot.continuation).toBe("office"); expect(snapshot.credits.balance).toBe(500);
    expect(request.mock.calls[1][0]).toMatchObject({ action: "createLocalCareer", ...o, clubOptionID: "custom" });
    expect(Object.keys(snapshot.capabilities).filter(k => snapshot.capabilities[k as keyof typeof snapshot.capabilities])).toEqual(["currentSave"]);
  });
  it("unknown write survives free read and only original finish releases it", async () => {
    const { api, request } = transport("loaded-current-library", "uncommitted-load-unknown", "retained-original-paid-load-pending-library", "finished-original-paid-load");
    const library = await api.localLibrary(), o = localOrigin(library);
    await expect(api.loadLocalCareer(o, library.accountRevision, library.careers.find(c => c.name === "QA061 Second Career")!.id)).rejects.toMatchObject({ disposition: "outcomeUnknown" });
    const read = await api.localLibrary(o);
    const calls = request.mock.calls.length;
    await expect(api.saveLocalCareer(o, read.currentCareerID!, read.accountRevision)).rejects.toMatchObject({ code: "pendingAction" });
    expect(request).toHaveBeenCalledTimes(calls);
    const finished = await api.finishLocalPendingAction(o, read.accountRevision);
    if (!("career" in finished)) throw new Error("Expected paid-load recovery snapshot");
    expect(finished.continuation).toBe("office");
    expect(request.mock.calls.at(-1)?.[0]).toEqual({ action: "finishLocalPendingAction", ...o, expectedAccountRevision: read.accountRevision });
  });
  it("known committed nonOffice load allows free required-step library, not replay", async () => {
    const { api, request } = transport("before-required-load-library", "known-committed-nonOffice-view-unavailable", "free-resumed-required-step-library");
    const library = await api.localLibrary(), o = localOrigin(library);
    const target = library.careers.find(c => c.name === "QA061 Career")!;
    await expect(api.loadLocalCareer(o, library.accountRevision, target.id)).rejects.toMatchObject({ disposition: "snapshotUnavailable" });
    const required = await api.resumeLocalCareer(o) as LocalLibrary;
    expect(required.pendingAction?.action).toMatch(/^required\./);
    expect(request.mock.calls.map(([m]) => m.action)).toEqual(["localLibrary", "loadLocalCareer", "resumeLocalCareer"]);
  });
  it("strictly fences late epochs and disconnects once", async () => {
    const invalidate = vi.fn(); let calls = 0;
    const request = vi.fn(async () => { const reply = stage("empty-library"); if (calls++ > 0) reply.value.viewEpoch = "foreign-document"; return reply; });
    const api = createBackendLocalGamePlatform({ request }, invalidate), library = await api.localLibrary();
    await expect(api.localLibrary(localOrigin(library))).rejects.toMatchObject({ disposition: "contextInvalid" });
    expect(invalidate).toHaveBeenCalledTimes(1);
    await expect(api.localLibrary()).rejects.toMatchObject({ disposition: "contextInvalid" });
    expect(request).toHaveBeenCalledTimes(2);
  });
  it("blocks concurrent dispatch and accepts only the original awaited reply", async () => {
    let resolve!: (v: unknown) => void;
    const request = vi.fn(() => new Promise<unknown>(r => { resolve = r; })), api = createBackendLocalGamePlatform({ request });
    const first = api.localLibrary();
    await expect(api.localLibrary()).rejects.toMatchObject({ code: "busy" });
    resolve(stage("empty-library")); await first; expect(request).toHaveBeenCalledTimes(1);
  });
  it("treats malformed mutation success as unknown instead of safe rejection", async () => {
    const { api, request } = transport("two-career-library"); const library = await api.localLibrary();
    request.mockImplementationOnce(async () => ({ kind: "snapshot", value: {} }));
    await expect(api.saveLocalCareer(localOrigin(library), library.currentCareerID!, library.accountRevision)).rejects.toMatchObject({ disposition: "outcomeUnknown" });
  });
  it("rejects stale account and career revisions from genuine later snapshots", async () => {
    const late = stage("saved-office-snapshot"), earlier = stage("created-office-snapshot");
    const request = vi.fn().mockResolvedValueOnce(late).mockResolvedValueOnce(earlier), api = createBackendLocalGamePlatform({ request });
    // Bootstrap is library-only: bind actual library first, then use real saved and old snapshots.
    request.mockReset().mockResolvedValueOnce(stage("empty-library")).mockResolvedValueOnce(late).mockResolvedValueOnce(earlier);
    const library = await api.localLibrary(), o = localOrigin(library);
    await api.resumeLocalCareer(o);
    await expect(api.resumeLocalCareer(o)).rejects.toMatchObject({ disposition: "readUnavailable" });
  });
});
