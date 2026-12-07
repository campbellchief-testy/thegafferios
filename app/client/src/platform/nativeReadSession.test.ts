import { describe, expect, it, vi } from "vitest";
import { browserCryptoCapabilities, createNativeReadSession, nativeBridge, nativeOperationID, type NativeStatus } from "./nativeReadSession";

function fixture() {
  let state: NativeStatus = { account: { id: 1, email: "alpha@example.test", role: "player", account_state: "active" }, epoch: 3, uncertainAuthentication: false, domainWritesEnabled: false };
  let read = async (_message: Record<string, unknown>): Promise<unknown> => ({ status: 200, body: JSON.stringify({ data: { careers: [] } }), headers: {}, epoch: state.epoch });
  const request = vi.fn(async (message: Record<string, unknown>) => message.action === "status" ? structuredClone(state) : read(message));
  return { bridge: { version: 1 as const, request }, set: (value: Partial<NativeStatus>) => { state = { ...state, ...value }; }, reader: (fn: typeof read) => { read = fn; } };
}
const tick = () => new Promise<void>((resolve) => setTimeout(resolve, 0));

describe("native read connection", () => {
  it("requires an explicit recognized bridge and reports actual crypto without polyfilling it", () => {
    expect(nativeBridge(undefined)).toBeUndefined(); expect(nativeBridge({ version: 2, request: () => {} })).toBeUndefined();
    expect(browserCryptoCapabilities(undefined)).toEqual({ randomUUID: false, getRandomValues: false });
  });
  it("delegates approved GETs with numeric account and epoch, never credentials or caller headers", async () => {
    const f = fixture(); const session = createNativeReadSession(f.bridge);
    await expect(session.platform.request("/careers", { headers: { Cookie: "caller", Authorization: "caller" } })).resolves.toEqual({ data: { careers: [] } });
    expect(f.bridge.request).toHaveBeenCalledWith({ action: "read", path: "/careers", accountID: 1, epoch: 3 });
  });
  it.each(["POST", "post", "PATCH", "DELETE", "HEAD"])("denies %s before contacting native", async (method) => {
    const f = fixture(); await expect(createNativeReadSession(f.bridge).platform.request("/careers", { method })).rejects.toMatchObject({ status: 403 }); expect(f.bridge.request).not.toHaveBeenCalled();
  });
  it("denies nonallowlisted native commands and catalogue checkout", async () => {
    const f = fixture(); const p = createNativeReadSession(f.bridge).platform;
    for (const path of ["/careers/1/loads", "/commerce/orders", "https://attacker.test/"]) await expect(p.request(path)).rejects.toMatchObject({ status: 403 });
    expect(f.bridge.request).not.toHaveBeenCalled();
  });
  it("accepts explicit null Apple profile email without enabling writes", async () => {
    const f = fixture(); f.set({ account: { id: 1, email: null, role: "player", account_state: "active" } });
    const session = createNativeReadSession(f.bridge);
    await expect(session.current()).resolves.toMatchObject({ account: { id: 1, email: null }, domainWritesEnabled: false });
    await expect(session.platform.request("/careers")).resolves.toEqual({ data: { careers: [] } });
  });
  it.each([undefined, 1, false])("rejects missing or mistyped Apple profile email %#", async (email) => {
    const f = fixture(); f.set({ account: { id: 1, email: email as unknown as string, role: "player", account_state: "active" } });
    await expect(createNativeReadSession(f.bridge).current()).rejects.toMatchObject({ status: 502 });
  });
  it("serializes legitimate concurrent screen reads without retrying them", async () => {
    const f = fixture(); let active = 0; let maximum = 0;
    f.reader(async () => { active++; maximum = Math.max(maximum, active); await tick(); active--; return { status: 200, epoch: 3, body: '{"data":{}}' }; });
    const p = createNativeReadSession(f.bridge).platform;
    await Promise.all([p.request("/careers"), p.request("/me/credits"), p.request("/career-setup")]);
    expect(maximum).toBe(1); expect(f.bridge.request.mock.calls.filter(([m]) => m.action === "read")).toHaveLength(3);
  });
  it("rejects a queued prior-account read before dispatch after account changes", async () => {
    const f = fixture(); let release!: () => void;
    f.reader(async () => { await new Promise<void>((r) => { release = r; }); return { status: 200, epoch: 3, body: '{"data":{}}' }; });
    const p = createNativeReadSession(f.bridge).platform;
    const first = p.request("/careers"); await tick(); const queued = p.request("/me/credits"); await tick();
    const failures = Promise.allSettled([first, queued]);
    f.set({ epoch: 4, account: { id: 2, email: "beta@example.test", role: "player", account_state: "active" } }); release();
    expect((await failures).map((x) => x.status)).toEqual(["rejected", "rejected"]);
    expect(f.bridge.request.mock.calls.filter(([m]) => m.action === "read")).toHaveLength(1);
  });
  it("discards a stale reply even for the same account at a new epoch", async () => {
    const f = fixture(); f.reader(async () => { f.set({ epoch: 4 }); return { status: 200, epoch: 3, body: '{"data":{"old":true}}' }; });
    await expect(createNativeReadSession(f.bridge).platform.request("/careers")).rejects.toMatchObject({ status: 409 });
  });
  it("accepts native identity-confirmation epoch advancement only with current reply epoch", async () => {
    const f = fixture(); f.reader(async () => { f.set({ epoch: 4 }); return { status: 200, epoch: 4, body: '{"data":{"id":1}}' }; });
    await expect(createNativeReadSession(f.bridge).platform.request("/auth/me")).resolves.toEqual({ data: { id: 1 } });
  });
  it("notifies signed-out state after an expired native read and never returns its body", async () => {
    const f = fixture(); const changed = vi.fn(); f.reader(async () => { f.set({ account: null, epoch: 4 }); throw new Error("staleReply"); });
    await expect(createNativeReadSession(f.bridge, changed).platform.request("/careers")).rejects.toMatchObject({ status: 503 });
    expect(changed).toHaveBeenLastCalledWith(expect.objectContaining({ account: null }));
  });
  it.each([null, {}, { status: 200, epoch: 3, body: "<html>" }, { status: 200, epoch: 3, body: "{}" }])("rejects malformed reply %#", async (reply) => {
    const f = fixture(); f.reader(async () => reply);
    await expect(createNativeReadSession(f.bridge).platform.request("/careers")).rejects.toMatchObject({ status: 502 });
  });
  it("preserves explicit server errors, releases queue after rejection and sends no retry", async () => {
    const f = fixture(); f.reader(async () => ({ status: 429, epoch: 3, body: '{"error":{"message":"Slow down"}}' }));
    const p = createNativeReadSession(f.bridge).platform;
    await expect(p.request("/careers")).rejects.toMatchObject({ status: 429 });
    f.reader(async () => ({ status: 200, epoch: 3, body: '{"data":{}}' })); await p.request("/careers");
    expect(f.bridge.request.mock.calls.filter(([m]) => m.action === "read")).toHaveLength(2);
  });
  it("fails closed for unknown authentication and malformed native status", async () => {
    const f = fixture(); f.set({ uncertainAuthentication: true });
    await expect(createNativeReadSession(f.bridge).platform.request("/careers")).rejects.toMatchObject({ status: 401 });
    await expect(createNativeReadSession({ version: 1, request: async () => ({ epoch: 0 }) }).current()).rejects.toMatchObject({ status: 502 });
  });
  it("uses the explicit asynchronous secure UUID provider and rejects malformed identifiers", async () => {
    await expect(nativeOperationID({ version: 1, request: async () => ({ operationID: "12345678-1234-4123-8123-123456789abc" }) })).resolves.toBe("12345678-1234-4123-8123-123456789abc");
    await expect(nativeOperationID({ version: 1, request: async () => ({ operationID: "insecure" }) })).rejects.toMatchObject({ status: 502 });
  });
});
