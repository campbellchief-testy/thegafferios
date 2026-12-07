import { ApiRequestError } from "../game/apiRequestError";
import { createReadOnlyPlayerGame, type PlayerGamePlatform } from "./playerGamePlatform";

export type NativeBridge = { readonly version: 1; request: (message: Record<string, unknown>) => Promise<unknown> };
export type NativeIdentity = { id: number; email: string | null; role: string; account_state: "active" };
export type NativeStatus = { account: NativeIdentity | null; epoch: number; uncertainAuthentication: boolean; domainWritesEnabled: false };
export function nativeBridge(value: unknown): NativeBridge | undefined {
  if (typeof value !== "object" || value === null || !("version" in value) || value.version !== 1 || !("request" in value) || typeof value.request !== "function") return;
  return value as NativeBridge;
}
function status(value: unknown): NativeStatus {
  if (typeof value !== "object" || value === null) throw new ApiRequestError(502, "The native connection returned an unreadable status.");
  const data = value as Record<string, unknown>;
  if (!Number.isSafeInteger(data.epoch) || (data.epoch as number) < 0 || typeof data.uncertainAuthentication !== "boolean" || data.domainWritesEnabled !== false) throw new ApiRequestError(502, "The native connection returned an unreadable status.");
  if (data.account != null) {
    const account = data.account as Partial<NativeIdentity>;
    if (!Number.isSafeInteger(account.id) || account.id! <= 0 || (account.email !== null && typeof account.email !== "string") || !["player", "administrator"].includes(account.role ?? "") || account.account_state !== "active") throw new ApiRequestError(502, "The native connection returned an unreadable identity.");
  }
  if (!("account" in data)) throw new ApiRequestError(502, "The native connection returned an unreadable status.");
  return data as NativeStatus;
}

// The async native UUID provider is explicit. It never replaces synchronous browser crypto APIs.
export async function nativeOperationID(bridge: NativeBridge): Promise<string> {
  const value = await bridge.request({ action: "secureUUID" });
  const id = typeof value === "object" && value !== null && "operationID" in value ? value.operationID : undefined;
  if (typeof id !== "string" || !/^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$/.test(id)) throw new ApiRequestError(502, "The native secure identifier is unavailable.");
  return id;
}
export function browserCryptoCapabilities(value: Pick<Crypto, "randomUUID" | "getRandomValues"> | undefined) {
  return { randomUUID: typeof value?.randomUUID === "function", getRandomValues: typeof value?.getRandomValues === "function" };
}
export function createNativeReadSession(bridge: NativeBridge, changed: (value: NativeStatus) => void = () => {}) {
  let queue: Promise<unknown> = Promise.resolve();
  async function current(): Promise<NativeStatus> {
    const value = status(await bridge.request({ action: "status" })); changed(value); return value;
  }
  function matches(value: NativeStatus, captured: NativeStatus) {
    return value.account !== null && value.account.id === captured.account?.id && value.epoch === captured.epoch && !value.uncertainAuthentication;
  }
  const platform: PlayerGamePlatform = createReadOnlyPlayerGame(async (path) => {
    // Capture identity before enqueueing, rather than adopting whoever is signed in when this job runs.
    const captured = await current();
    if (!captured.account || captured.uncertainAuthentication) throw new ApiRequestError(401, "An active native account is required.");
    const result = queue.catch(() => {}).then(async () => {
      try {
        if (!matches(await current(), captured)) throw new ApiRequestError(409, "The native account changed. Reopen the game.");
        const raw = await bridge.request({ action: "read", path, accountID: captured.account!.id, epoch: captured.epoch });
        const after = await current();
        if (typeof raw !== "object" || raw === null) throw new ApiRequestError(502, "The native connection returned an unreadable response.");
        const reply = raw as Record<string, unknown>;
        if (!Number.isSafeInteger(reply.epoch) || (reply.epoch as number) < 0) throw new ApiRequestError(502, "The native connection returned an unreadable response.");
        // Only explicit identity confirmation can advance this request's epoch.
        if ((path !== "/auth/me" && after.epoch !== captured.epoch) || (path === "/auth/me" && after.epoch !== captured.epoch + 1)) throw new ApiRequestError(409, "The native account changed. Reopen the game.");
        if (!after.account || after.account.id !== captured.account!.id || after.uncertainAuthentication || reply.epoch !== after.epoch) throw new ApiRequestError(409, "The native account changed. Reopen the game.");
        if (!Number.isInteger(reply.status) || (reply.status as number) < 100 || (reply.status as number) > 599 || typeof reply.body !== "string" || reply.body.length > 32 * 1024 * 1024) throw new ApiRequestError(502, "The native connection returned an unreadable response.");
        let payload: unknown;
        try { payload = JSON.parse(reply.body); } catch { throw new ApiRequestError(502, "The native connection returned an unreadable response."); }
        if ((reply.status as number) < 200 || (reply.status as number) >= 300) {
          const error = payload as { error?: { message?: unknown } };
          throw new ApiRequestError(reply.status as number, typeof error?.error?.message === "string" ? error.error.message : "The game request was rejected.");
        }
        return payload;
      } catch (error) {
        // Refresh identity for UI sign-out only. This never acknowledges or resends a domain operation.
        try { await current(); } catch { /* Keep the original failure; never send a fallback request. */ }
        if (error instanceof ApiRequestError) throw error;
        throw new ApiRequestError(503, "The native connection could not complete this read.");
      }
    });
    queue = result;
    return result;
  });
  return { platform, current };
}
