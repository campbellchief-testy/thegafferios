import { describe, expect, it, vi } from "vitest";
import { createBackendLocalGamePlatform } from "./backendLocalGamePlatform";
import type { CareerID } from "./localGamePlatform";

const id = "20000000-0000-4000-8000-000000000001" as CareerID;
const origin = {
  expectedNativeAccountEpoch: "qa069-account",
  expectedViewEpoch: "qa069-document",
};
const rejected = {
  kind: "rejectedBeforeAcceptance",
  error: { code: "domainRejected", disposition: "rejectedBeforeAcceptance" },
};

describe("typed squad and transfer actions069", () => {
  it("dispatches the eight closed action names and fields", async () => {
    const request = vi.fn(async (_message: Record<string, unknown>) => rejected);
    const api = createBackendLocalGamePlatform({ version: 2, request });
    const actions: [() => Promise<unknown>, string, string, number | string][] = [
      [() => api.listLocalPlayer!(origin, id, 7, 3), "listLocalPlayer", "selectionKey", 3],
      [() => api.withdrawLocalPlayerListing!(origin, id, 7, 3), "withdrawLocalPlayerListing", "selectionKey", 3],
      [() => api.shortlistLocalPlayer!(origin, id, 7, "player-3"), "shortlistLocalPlayer", "shortlistKey", "player-3"],
      [() => api.removeLocalShortlistPlayer!(origin, id, 7, "free-target"), "removeLocalShortlistPlayer", "shortlistKey", "free-target"],
      [() => api.acceptLocalIncomingOffer!(origin, id, 7, "offer.3"), "acceptLocalIncomingOffer", "offerKey", "offer.3"],
      [() => api.rejectLocalIncomingOffer!(origin, id, 7, "offer_4"), "rejectLocalIncomingOffer", "offerKey", "offer_4"],
      [() => api.moveLocalPlayerToReserves!(origin, id, 7, 3), "moveLocalPlayerToReserves", "selectionKey", 3],
      [() => api.moveLocalPlayerToMainSquad!(origin, id, 7, 3), "moveLocalPlayerToMainSquad", "selectionKey", 3],
    ];
    for (const [invoke, action, field, value] of actions) {
      await expect(invoke()).rejects.toMatchObject({ code: "domainRejected" });
      expect(request.mock.calls.at(-1)?.[0]).toMatchObject({ action, careerID: id, expectedAccountRevision: 7, [field]: value });
    }
    expect(request).toHaveBeenCalledTimes(8);
  });

  it("rejects invalid typed keys before bridge dispatch", async () => {
    const request = vi.fn(async (_message: Record<string, unknown>) => rejected);
    const api = createBackendLocalGamePlatform({ version: 2, request });
    const invalid = [
      () => api.listLocalPlayer!(origin, id, 7, -1),
      () => api.shortlistLocalPlayer!(origin, id, 7, "player-01"),
      () => api.shortlistLocalPlayer!(origin, id, 7, "free-"),
      () => api.acceptLocalIncomingOffer!(origin, id, 7, "bad offer"),
    ];
    for (const invoke of invalid)
      await expect(Promise.resolve().then(invoke)).rejects.toMatchObject({ code: "invalidRequest" });
    expect(request).not.toHaveBeenCalled();
  });
});
