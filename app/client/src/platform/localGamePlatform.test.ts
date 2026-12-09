import { describe, expect, it, vi } from "vitest";
import { readFileSync } from "node:fs";
import { runInNewContext } from "node:vm";
import {
  createLocalGamePlatform,
  isNextFriendlyIndex,
  type NextFriendlyIndex,
  decodeLocalLibrary,
  decodeLocalSnapshot,
  localBridge,
  localDraftStorage,
  validateLocalSelection,
  type CareerID,
  type LocalOrigin,
} from "./localGamePlatform";
import { defaultTeamTactics } from "../game/teamTactics";
const origin: LocalOrigin = {
  expectedNativeAccountEpoch: "test-origin-account",
  expectedViewEpoch: "test-origin-document",
};
const careerID = "00000000-0000-0000-0000-000000000001" as CareerID;
const selection = {
  starting: Array.from({ length: 11 }, (_, i) => i),
  bench: [11, 12, 13, 14, 15],
  formation: "4-4-2-standard",
  mentality: "balanced",
  tactics: { ...defaultTeamTactics },
  individual_tactics: {},
  planned_substitutions: [],
};
// These tests exercise negative protocol/request boundaries only. There is no invented successful career/library wrapper.
describe("dedicated local boundary before genuine native captures", () => {
  it.each([
    undefined,
    null,
    {},
    { version: 2, request: vi.fn() },
    { version: 1, request: "fetch" },
  ])("refuses unsupported local bridge %# without falling back", (bridge) => {
    expect(localBridge(bridge)).toBeUndefined();
  });
  it("does not call native, fetch or old adapters merely by constructing the platform", () => {
    const request = vi.fn();
    createLocalGamePlatform({ request });
    expect(request).not.toHaveBeenCalled();
  });
  it("refuses caller-selected epochs before trusted bootstrap", async () => {
    const request = vi.fn(),
      api = createLocalGamePlatform({ request });
    await expect(api.resumeLocalCareer(origin)).rejects.toMatchObject({
      code: "contextInvalid",
    });
    await expect(api.localLibrary(origin)).rejects.toMatchObject({
      code: "contextInvalid",
    });
    await expect(
      api.saveLocalCareer(origin, careerID, 1),
    ).rejects.toMatchObject({ code: "contextInvalid" });
    expect(request).not.toHaveBeenCalled();
  });
  it.each([true, 0, -1, 1.5, Number.MAX_SAFE_INTEGER + 1])(
    "rejects unsafe revision %s before any load/debit request",
    async (revision) => {
      const request = vi.fn(),
        api = createLocalGamePlatform({ request });
      await expect(
        api.loadLocalCareer(origin, revision as number, careerID),
      ).rejects.toMatchObject({
        code: "invalidRequest",
        disposition: "rejectedBeforeAcceptance",
      });
      expect(request).not.toHaveBeenCalled();
    },
  );
  it.each([
    1,
    "1",
    "UPPERCASE-UUID",
    "../../career",
    "https://game.invalid/career",
    "00000000-0000-0000-0000-00000000000A",
  ])("rejects numeric/path/noncanonical career target %#", async (id) => {
    const request = vi.fn(),
      api = createLocalGamePlatform({ request });
    await expect(
      api.loadLocalCareer(origin, 1, id as CareerID),
    ).rejects.toMatchObject({ code: "invalidRequest" });
    expect(request).not.toHaveBeenCalled();
  });
  it("rejects source/seed/UUID selectors and unsupported manual-name creation extras", async () => {
    const request = vi.fn(),
      api = createLocalGamePlatform({ request });
    await expect(
      api.createLocalCareer(origin, {
        expectedAccountRevision: 1,
        careerName: "Local",
        clubOptionID: "approved",
        countryOptionID: "approved",
        source: "world",
        seed: 42,
      } as Parameters<typeof api.createLocalCareer>[1]),
    ).rejects.toMatchObject({ code: "invalidRequest" });
    expect(request).not.toHaveBeenCalled();
  });
  it.each([
    { ...selection, seed: 1 },
    { ...selection, fixture_index: -4 },
    { ...selection, userControlled: true },
    { ...selection, compactFrames: true },
    { ...selection, starting: [true, ...selection.starting.slice(1)] },
    { ...selection, starting: [...selection.starting.slice(0, 10), 0] },
    { ...selection, bench: [0] },
    { ...selection, bench: [11, 12, 13, 14, 15, 16] },
    {
      ...selection,
      tactics: { ...defaultTeamTactics, aggression: "get-stuck-in" },
    },
    { ...selection, formation: "invented" },
    { ...selection, mentality: "aggressive" },
    { ...selection, tactics: { ...defaultTeamTactics, passing: "teleport" } },
    { ...selection, individual_tactics: { "01": { passing: "short-passes" } } },
    {
      ...selection,
      planned_substitutions: [
        { outgoing_player_key: 1, incoming_player_key: 11, earliest_minute: 0 },
      ],
    },
    {
      ...selection,
      planned_substitutions: [
        {
          outgoing_player_key: 1,
          incoming_player_key: 11,
          earliest_minute: 80,
          new_slot_index: 11,
        },
      ],
    },
  ])(
    "rejects invalid selection boundary %# without computing a world/result",
    (value) => {
      expect(() => validateLocalSelection(value)).toThrow();
    },
  );
  it("accepts only the genuine seven tactic pairs, including go-in-hard", () => {
    expect(
      validateLocalSelection({
        ...selection,
        tactics: { ...defaultTeamTactics, aggression: "go-in-hard" },
      }).tactics.aggression,
    ).toBe("go-in-hard");
    expect(
      validateLocalSelection({
        ...selection,
        tactics: { ...defaultTeamTactics, aggression: "avoid-injury" },
      }).tactics.aggression,
    ).toBe("avoid-injury");
  });
  it("has no global storage fallback before native draft scope exists", () => {
    const storage = {
      getItem: vi.fn(),
      setItem: vi.fn(),
      removeItem: vi.fn(),
    } as unknown as Storage;
    const unbound = localDraftStorage(storage);
    expect(unbound.getItem("team")).toBeNull();
    unbound.setItem("team", "draft");
    unbound.removeItem("team");
    expect(storage.getItem).not.toHaveBeenCalled();
    expect(storage.setItem).not.toHaveBeenCalled();
    expect(storage.removeItem).not.toHaveBeenCalled();
    localDraftStorage(storage, "a".repeat(64)).setItem("team", "draft");
    expect(storage.setItem).toHaveBeenCalledExactlyOnceWith(
      `local-${"a".repeat(64)}:team`,
      "draft",
    );
  });
  it.each([
    undefined,
    null,
    [],
    { schemaVersion: 99 },
    { schemaVersion: 1, accountRevision: true },
    { schemaVersion: 1, credits: { balance: 500, unlimited: true } },
    {
      schemaVersion: 1,
      career: { id: 1, recovery_status: "healthy", manual_saves: [] },
    },
  ])("rejects incomplete/legacy/unsupported wrappers %#", (value) => {
    expect(() => decodeLocalLibrary(value)).toThrow();
    expect(() => decodeLocalSnapshot(value)).toThrow();
  });
  it("keeps initial native-identity absence truthful and sends no account selector", async () => {
    const request = vi.fn(async () => ({
      kind: "unavailableRead",
      error: { code: "nativeIdentityRequired", disposition: "contextInvalid" },
    }));
    const api = createLocalGamePlatform({ request });
    await expect(api.localLibrary()).rejects.toMatchObject({
      code: "nativeIdentityRequired",
      disposition: "contextInvalid",
    });
    expect(request).toHaveBeenCalledExactlyOnceWith({ action: "localLibrary" });
  });
  it("preserves known preacceptance rejection without turning it into an unknown accepted outcome", async () => {
    const request = vi.fn(async () => ({
      kind: "rejectedBeforeAcceptance",
      error: {
        code: "appleSignInCancelled",
        disposition: "rejectedBeforeAcceptance",
      },
    }));
    const api = createLocalGamePlatform({ request });
    await expect(api.nativeSignIn()).rejects.toMatchObject({
      code: "appleSignInCancelled",
      disposition: "rejectedBeforeAcceptance",
    });
    expect(request).toHaveBeenCalledExactlyOnceWith({ action: "nativeSignIn" });
  });
  it("rejects malformed/unknown native errors without exposing raw details", async () => {
    const request = vi.fn(async () => ({
      kind: "unavailableRead",
      error: {
        code: "private-provider-token",
        disposition: "readUnavailable",
        raw: "secret",
      },
    }));
    const api = createLocalGamePlatform({ request });
    await expect(api.localLibrary()).rejects.not.toHaveProperty(
      "message",
      expect.stringContaining("secret"),
    );
    expect(request).toHaveBeenCalledTimes(1);
  });
  it("production composition has no remote session/receipt or API fallback", () => {
    const source = readFileSync(
      new URL("../NativeApp.tsx", import.meta.url),
      "utf8",
    );
    expect(source).toContain("gafferLocal");
    expect(source).not.toMatch(
      /createNativeReadSession|createNativeCareerLoad|createNativeFirstFriendly|createNativeWeeklyAccounts|createNativeClubDecisions|createNativeOfferReview|fetch\(|gafferNative/,
    );
  });
});

// The script is exported by the actual compiled native WKUserScript producer, never a hand-built API.
it.skipIf(!process.env.GAFFER_NATIVE_INJECTION_SOURCE)(
  "accepts actual generated native bootstrap through actual client guard",
  async () => {
    const sent: Record<string, unknown>[] = [];
    const sandbox: Record<string, unknown> = {
      webkit: {
        messageHandlers: {
          gafferLocal: {
            postMessage: (message: Record<string, unknown>) => {
              sent.push(message);
              return Promise.resolve(undefined);
            },
          },
          gafferLocalBlocked: { postMessage: () => undefined },
        },
      },
      navigator: { sendBeacon: () => true },
      document: { addEventListener: () => undefined },
      XMLHttpRequest: function () {},
    };
    runInNewContext(
      `globalThis.window = globalThis;\n${readFileSync(process.env.GAFFER_NATIVE_INJECTION_SOURCE!, "utf8")}`,
      sandbox,
    );
    const api = sandbox.gafferLocal as Record<string, unknown>;
    const accepted = localBridge(api); // Actual production TypeScript guard, not a duplicated predicate.
    expect(accepted).toBeDefined();
    expect(api.version).toBe(1);
    expect(Object.isFrozen(api)).toBe(true);
    await accepted!.request({ action: "localLibrary" });
    expect(sent).toHaveLength(1);
    expect(sent[0]).toMatchObject({ action: "localLibrary", version: 1 });
    expect(sent[0].binding).toMatch(/^[0-9a-f-]{36}$/);
    await expect(
      accepted!.request({ action: "localLibrary", version: 1 }),
    ).rejects.toThrow("invalidRequest");
    await expect(
      accepted!.request({ action: "localLibrary", binding: "caller" }),
    ).rejects.toThrow("invalidRequest");
    expect(sent).toHaveLength(1);
  },
);

describe("bounded next-friendly R4 requests", () => {
  it.each([true, false, "-3", -4, 0, -2.5, null, undefined, Number.NaN])(
    "rejects unsupported fixture index %s before dispatch",
    async (index) => {
      const request = vi.fn(),
        api = createLocalGamePlatform({ request });
      await expect(
        api.playLocalNextFriendly(
          origin,
          careerID,
          1,
          index as NextFriendlyIndex,
          selection,
          "full",
        ),
      ).rejects.toMatchObject({
        code: "invalidRequest",
        disposition: "rejectedBeforeAcceptance",
      });
      expect(request).not.toHaveBeenCalled();
    },
  );
  it.each([-3, -2, -1])("recognizes only the exact next index %s", (index) =>
    expect(isNextFriendlyIndex(index)).toBe(true),
  );
  it("keeps the real historical R3 Snapshot unsupported instead of inventing the new flag", () => {
    const historical = JSON.parse(
      readFileSync(
        new URL(
          "../../e2e/fixtures/local-controller-public.json",
          import.meta.url,
        ),
        "utf8",
      ),
    );
    const snapshot = historical.cases.find(
      (item: { id: string }) => item.id === "created-career",
    ).reply.value;
    expect(snapshot.capabilities).not.toHaveProperty("playNextFriendly");
    expect(Object.keys(snapshot.capabilities)).toHaveLength(14);
    expect(() => decodeLocalSnapshot(snapshot)).toThrow();
  });
});
