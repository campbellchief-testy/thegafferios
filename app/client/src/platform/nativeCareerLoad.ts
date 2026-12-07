import { ApiRequestError } from "../game/apiRequestError";
import type { NativeBridge, NativeStatus } from "./nativeReadSession";
import type { PlayerRequest } from "./playerGamePlatform";

export type CareerLoadPhase =
  | "empty"
  | "prepared"
  | "dispatched"
  | "unknown"
  | "rejected"
  | "confirmed"
  | "consumed"
  | "unavailable";
export type CareerLoadStatus = {
  accountID: number;
  epoch: number;
  careerID: number | null;
  phase: CareerLoadPhase;
  reason: string | null;
  canCheckReceipt: boolean;
  canContinue: boolean;
  canResume: boolean;
  confirmationID?: string;
};
export type CareerIdentity = { id: number; version: number };
export type NativeCareerLoad = ReturnType<typeof createNativeCareerLoad>;
const positiveID = (value: unknown): value is number =>
  Number.isSafeInteger(value) && (value as number) > 0;
const version = (value: unknown): value is number =>
  Number.isSafeInteger(value) && (value as number) >= 0;
const malformed = () =>
  new ApiRequestError(
    502,
    "Saved-load recovery is unavailable. No new load was started.",
  );
const contextChanged = () =>
  new ApiRequestError(409, "The native account changed. Reopen the game.");
function identity(value: unknown, careerID: number): CareerIdentity {
  const data = value as Partial<CareerIdentity> | null;
  if (!data || data.id !== careerID || !positiveID(data.version))
    throw malformed();
  return data as CareerIdentity;
}

// This capability never exposes a request URL, receipt, UUID, permit or historical wallet balance.
export function createNativeCareerLoad(
  bridge: NativeBridge,
  current: () => Promise<NativeStatus>,
  owner: NativeStatus,
) {
  if (
    !owner.account ||
    owner.uncertainAuthentication ||
    !positiveID(owner.account.id) ||
    !version(owner.epoch)
  )
    throw contextChanged();
  const accountID = owner.account.id;
  const epoch = owner.epoch;
  let latestConfirmation: { careerID: number; id: string } | undefined;
  let pending = false;
  async function assertCurrent() {
    const now = await current();
    if (
      now.account?.id !== accountID ||
      now.epoch !== epoch ||
      now.uncertainAuthentication
    ) {
      latestConfirmation = undefined;
      throw contextChanged();
    }
  }
  async function action(
    name: string,
    careerID?: number,
    confirmationID?: string,
  ) {
    if (pending)
      throw new ApiRequestError(409, "Wait for the current saved-load check.");
    if (careerID !== undefined && !positiveID(careerID)) throw malformed();
    pending = true;
    try {
      await assertCurrent();
      const raw = await bridge.request({
        action: name,
        accountID,
        epoch,
        ...(careerID === undefined ? {} : { careerID }),
        ...(confirmationID === undefined ? {} : { confirmationID }),
      });
      await assertCurrent();
      if (typeof raw !== "object" || raw === null) throw malformed();
      const data = raw as CareerLoadStatus & { career?: CareerIdentity };
      const replyKeys = [
        "accountID",
        "epoch",
        "careerID",
        "phase",
        "reason",
        "canCheckReceipt",
        "canContinue",
        "canResume",
      ];
      if (name === "checkCareerLoadReceipt" && data.canContinue === true)
        replyKeys.push("confirmationID");
      if (name === "resumeCareerWithoutCharge") replyKeys.push("career");
      if (
        Object.keys(data).length !== replyKeys.length ||
        !Object.keys(data).every((key) => replyKeys.includes(key))
      )
        throw malformed();
      const phases: CareerLoadPhase[] = [
        "empty",
        "prepared",
        "dispatched",
        "unknown",
        "rejected",
        "confirmed",
        "consumed",
        "unavailable",
      ];
      if (
        data.accountID !== accountID ||
        data.epoch !== epoch ||
        !phases.includes(data.phase) ||
        (data.careerID !== null && !positiveID(data.careerID)) ||
        (careerID !== undefined && data.careerID !== careerID) ||
        !(
          data.reason === null ||
          (typeof data.reason === "string" && data.reason.length <= 240)
        ) ||
        typeof data.canCheckReceipt !== "boolean" ||
        typeof data.canContinue !== "boolean" ||
        typeof data.canResume !== "boolean"
      )
        throw malformed();
      if (
        (["empty", "unavailable"].includes(data.phase) &&
          (data.canCheckReceipt || data.canContinue || data.canResume)) ||
        (data.phase === "empty" && data.careerID !== null) ||
        (!["empty", "unavailable"].includes(data.phase) &&
          data.careerID === null) ||
        data.canResume !== ["confirmed", "consumed"].includes(data.phase) ||
        (["confirmed", "consumed"].includes(data.phase) && data.canContinue) ||
        (data.canContinue &&
          (name !== "checkCareerLoadReceipt" ||
            !["dispatched", "unknown"].includes(data.phase) ||
            typeof data.confirmationID !== "string" ||
            !/^[A-Za-z0-9_-]{42}[AEIMQUYcgkosw048]$/.test(
              data.confirmationID,
            ))) ||
        (!data.canContinue && data.confirmationID !== undefined)
      )
        throw malformed();
      if (name === "resumeCareerWithoutCharge") {
        if (!data.canResume) throw malformed();
        identity(data.career, careerID!);
        if (
          Object.keys(data.career!).length !== 2 ||
          !Object.keys(data.career!).every((key) =>
            ["id", "version"].includes(key),
          )
        )
          throw malformed();
      }
      return data;
    } catch (error) {
      latestConfirmation = undefined;
      if (error instanceof ApiRequestError) throw error;
      throw new ApiRequestError(
        503,
        "The saved-load action could not be verified. Check saved load before continuing.",
      );
    } finally {
      pending = false;
    }
  }
  return {
    storageScope: `native-${accountID}-${epoch}`,
    assertCurrent,
    status: () => action("careerLoadStatus"),
    begin: (careerID: number) => {
      latestConfirmation = undefined;
      return action("beginCareerLoad", careerID);
    },
    async check(careerID: number) {
      latestConfirmation = undefined;
      const reply = await action("checkCareerLoadReceipt", careerID);
      if (reply.canContinue)
        latestConfirmation = { careerID, id: reply.confirmationID! };
      return reply;
    },
    async confirm(careerID: number) {
      const saved = latestConfirmation;
      latestConfirmation = undefined;
      if (!saved || saved.careerID !== careerID)
        throw new ApiRequestError(
          409,
          "Check saved load again before continuing.",
        );
      return action("confirmCareerLoad", careerID, saved.id);
    },
    async resume(careerID: number) {
      const reply = await action("resumeCareerWithoutCharge", careerID);
      return identity(reply.career, careerID);
    },
  };
}

// Commit no Office state until all seven projections and the current version agree.
export async function coherentCareerRead<T>(
  request: PlayerRequest,
  expected: CareerIdentity,
  read: () => Promise<T>,
) {
  const before = await request<{ career: CareerIdentity }>(
    `/careers/${expected.id}`,
  );
  const head = identity(before.data.career, expected.id);
  if (head.version !== expected.version)
    throw new ApiRequestError(
      409,
      "Career changed. Resume saved career again to refresh for free.",
    );
  const result = await read();
  const after = await request<{ career: CareerIdentity }>(
    `/careers/${expected.id}`,
  );
  if (identity(after.data.career, expected.id).version !== head.version)
    throw new ApiRequestError(
      409,
      "Career changed. Resume saved career again to refresh for free.",
    );
  return { result, career: before.data.career };
}

export function scopedGameStorage(storage: Storage, scope?: string) {
  const key = (value: string) => (scope ? `${scope}:${value}` : value);
  return {
    getItem: (value: string) => storage.getItem(key(value)),
    setItem: (value: string, data: string) => storage.setItem(key(value), data),
    removeItem: (value: string) => storage.removeItem(key(value)),
  };
}
