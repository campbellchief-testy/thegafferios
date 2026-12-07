import { describe, expect, it, vi } from "vitest";
import {
  coherentCareerRead,
  createNativeCareerLoad,
  scopedGameStorage,
} from "./nativeCareerLoad";
import type { NativeStatus } from "./nativeReadSession";
import type { PlayerRequest } from "./playerGamePlatform";

const owner: NativeStatus = {
  account: { id: 1, email: null, role: "player", account_state: "active" },
  epoch: 3,
  uncertainAuthentication: false,
  domainWritesEnabled: false,
};
const empty = {
  accountID: 1,
  epoch: 3,
  careerID: null,
  phase: "empty",
  reason: null,
  canCheckReceipt: false,
  canContinue: false,
  canResume: false,
};
const pending = {
  ...empty,
  careerID: 7,
  phase: "unknown",
  canCheckReceipt: true,
};
const completed = {
  ...pending,
  canContinue: true,
  confirmationID: "A".repeat(43),
};
const confirmed = {
  ...pending,
  phase: "confirmed",
  canCheckReceipt: false,
  canResume: true,
};
function fixture() {
  let state = structuredClone(owner);
  let reply: unknown = empty;
  const request = vi.fn(async (_message: Record<string, unknown>) => reply);
  const load = createNativeCareerLoad(
    { version: 1, request },
    async () => state,
    owner,
  );
  return {
    load,
    request,
    reply: (value: unknown) => {
      reply = value;
    },
    context: (value: NativeStatus) => {
      state = value;
    },
  };
}

describe("native-only ordinary career load capability", () => {
  it("does nothing on construction and sends only exact five-action keys; no JS UUID or POST", async () => {
    const f = fixture();
    expect(f.request).not.toHaveBeenCalled();
    await f.load.status();
    f.reply(pending);
    await f.load.begin(7);
    f.reply(completed);
    await f.load.check(7);
    f.reply(confirmed);
    await f.load.confirm(7);
    f.reply({ ...confirmed, career: { id: 7, version: 4 } });
    await expect(f.load.resume(7)).resolves.toEqual({ id: 7, version: 4 });
    expect(f.request.mock.calls.map(([message]) => message)).toEqual([
      { action: "careerLoadStatus", accountID: 1, epoch: 3 },
      { action: "beginCareerLoad", accountID: 1, epoch: 3, careerID: 7 },
      { action: "checkCareerLoadReceipt", accountID: 1, epoch: 3, careerID: 7 },
      {
        action: "confirmCareerLoad",
        accountID: 1,
        epoch: 3,
        careerID: 7,
        confirmationID: "A".repeat(43),
      },
      {
        action: "resumeCareerWithoutCharge",
        accountID: 1,
        epoch: 3,
        careerID: 7,
      },
    ]);
  });
  it("requires current check and consumes the local confirmation once", async () => {
    const f = fixture();
    f.reply(pending);
    await f.load.begin(7);
    await expect(f.load.confirm(7)).rejects.toMatchObject({ status: 409 });
    f.reply(completed);
    await f.load.check(7);
    f.reply(confirmed);
    await f.load.confirm(7);
    await expect(f.load.confirm(7)).rejects.toMatchObject({ status: 409 });
  });
  it("a newer failed observation invalidates an earlier completed receipt", async () => {
    const f = fixture();
    f.reply(completed);
    await f.load.check(7);
    f.reply({ ...pending, canContinue: true });
    await expect(f.load.check(7)).rejects.toMatchObject({ status: 502 });
    await expect(f.load.confirm(7)).rejects.toMatchObject({ status: 409 });
  });
  it.each([0, -1, 1.5, true, Number.MAX_SAFE_INTEGER + 1])(
    "rejects invalid career ID %s before dispatch",
    async (value) => {
      const f = fixture();
      await expect(f.load.begin(value as number)).rejects.toMatchObject({
        status: 502,
      });
      expect(f.request).not.toHaveBeenCalled();
    },
  );
  it.each([
    { ...empty, accountID: 2 },
    { ...empty, epoch: 4 },
    { ...empty, canResume: true },
    { ...empty, phase: "corrupt" },
    { ...empty, phase: "unknown" },
    { ...empty, reason: "x".repeat(241) },
    { ...completed, confirmationID: "a".repeat(43) },
    { ...completed, confirmationID: "A".repeat(44) },
  ])("fails closed for malformed/cross-context replies %#", async (reply) => {
    const f = fixture();
    f.reply(reply);
    await expect(f.load.status()).rejects.toMatchObject({ status: 502 });
  });
  it.each(["prepared", "rejected"])(
    "never accepts completed confirmation from blocking phase %s",
    async (phase) => {
      const f = fixture();
      f.reply(completed);
      await f.load.check(7);
      f.reply({ ...completed, phase });
      await expect(f.load.check(7)).rejects.toMatchObject({ status: 502 });
      await expect(f.load.confirm(7)).rejects.toMatchObject({ status: 409 });
      expect(
        f.request.mock.calls.some(
          ([message]) => message.action === "confirmCareerLoad",
        ),
      ).toBe(false);
    },
  );
  it.each([
    "receipt",
    "acknowledgement",
    "idempotency_key",
    "balance",
    "extra",
  ])("rejects extra native reply field %s", async (key) => {
    const f = fixture();
    f.reply({ ...completed, [key]: "untrusted material" });
    await expect(f.load.check(7)).rejects.toMatchObject({ status: 502 });
    await expect(f.load.confirm(7)).rejects.toMatchObject({ status: 409 });
  });
  it("rejects raw fields nested in the bounded resume identity", async () => {
    const f = fixture();
    f.reply({
      ...confirmed,
      career: { id: 7, version: 4, state: { private: true } },
    });
    await expect(f.load.resume(7)).rejects.toMatchObject({ status: 502 });
  });
  it("rejects missing mandatory safe reply fields", async () => {
    const f = fixture();
    const { reason: _reason, ...missing } = empty;
    f.reply(missing);
    await expect(f.load.status()).rejects.toMatchObject({ status: 502 });
  });
  it("rejects same-account epoch changes and stale late bodies", async () => {
    const f = fixture();
    f.request.mockImplementationOnce(async () => {
      f.context({ ...owner, epoch: 4 });
      return completed;
    });
    await expect(f.load.check(7)).rejects.toMatchObject({ status: 409 });
    await expect(f.load.begin(7)).rejects.toMatchObject({ status: 409 });
    expect(f.request).toHaveBeenCalledTimes(1);
  });
  it("never translates a missing capability/network failure into empty or successful load", async () => {
    const f = fixture();
    f.request.mockRejectedValueOnce(new Error("private provider body"));
    await expect(f.load.status()).rejects.toMatchObject({ status: 503 });
    expect(f.request).toHaveBeenCalledTimes(1);
  });
  it("prevents simultaneous begin dispatches", async () => {
    const f = fixture();
    f.reply(pending);
    const first = f.load.begin(7);
    await expect(f.load.begin(7)).rejects.toMatchObject({ status: 409 });
    await first;
    expect(f.request).toHaveBeenCalledTimes(1);
  });
  it.each([
    { id: 8, version: 4 },
    { id: 7, version: true },
    { id: 7, version: -1 },
  ])("rejects invalid free continuation %#", async (career) => {
    const f = fixture();
    f.reply({ ...confirmed, career });
    await expect(f.load.resume(7)).rejects.toMatchObject({ status: 502 });
  });
});

describe("normal successful begin reply", () => {
  it("accepts only the bounded committed acknowledgement result without confirmation material", async () => {
    const f = fixture();
    f.reply(confirmed);
    await expect(f.load.begin(7)).resolves.toEqual(confirmed);
    expect(f.request).toHaveBeenCalledExactlyOnceWith({
      action: "beginCareerLoad",
      accountID: 1,
      epoch: 3,
      careerID: 7,
    });
  });
  it("rejects a late successful begin when its original account epoch changed", async () => {
    const f = fixture();
    f.request.mockImplementationOnce(async () => {
      f.context({ ...owner, epoch: 4 });
      return confirmed;
    });
    await expect(f.load.begin(7)).rejects.toMatchObject({ status: 409 });
    expect(f.request).toHaveBeenCalledTimes(1);
  });
  it("cannot borrow a completed receipt token as a successful begin result", async () => {
    const f = fixture();
    f.reply({ ...confirmed, confirmationID: "A".repeat(43) });
    await expect(f.load.begin(7)).rejects.toMatchObject({ status: 502 });
  });
});

describe("coherent Office hydration", () => {
  function reads(versions: number[]) {
    let index = 0;
    const request: PlayerRequest = async <T>() => ({
      data: { career: { id: 7, version: versions[index++] } } as T,
    });
    return request;
  }
  it("returns projections only after both career heads agree with native continuation", async () => {
    const projections = vi.fn(async () => [1, 2, 3, 4, 5, 6, 7]);
    await expect(
      coherentCareerRead(reads([4, 4]), { id: 7, version: 4 }, projections),
    ).resolves.toMatchObject({ result: [1, 2, 3, 4, 5, 6, 7] });
    expect(projections).toHaveBeenCalledTimes(1);
  });
  it("rejects version advancement before first projection without reading models", async () => {
    const projections = vi.fn(async () => []);
    await expect(
      coherentCareerRead(reads([5]), { id: 7, version: 4 }, projections),
    ).rejects.toMatchObject({ status: 409 });
    expect(projections).not.toHaveBeenCalled();
  });
  it("rejects a writer racing the seven reads, with no compensating action", async () => {
    await expect(
      coherentCareerRead(
        reads([4, 5]),
        { id: 7, version: 4 },
        async () => "mixed",
      ),
    ).rejects.toMatchObject({ status: 409 });
  });
  it("keeps projection errors as failures", async () => {
    await expect(
      coherentCareerRead(reads([4]), { id: 7, version: 4 }, async () => {
        throw new Error("GET unavailable");
      }),
    ).rejects.toThrow("GET unavailable");
  });
  it("never reads prior-account or shared draft/replay keys", () => {
    const storage = {
      getItem: vi.fn(),
      setItem: vi.fn(),
      removeItem: vi.fn(),
    } as unknown as Storage;
    const scoped = scopedGameStorage(storage, "native-1-3");
    scoped.getItem("gaffer-live-match-7");
    scoped.setItem("gaffer-lineup-7", "draft");
    expect(storage.getItem).toHaveBeenCalledWith(
      "native-1-3:gaffer-live-match-7",
    );
    expect(storage.setItem).toHaveBeenCalledWith(
      "native-1-3:gaffer-lineup-7",
      "draft",
    );
  });
});
