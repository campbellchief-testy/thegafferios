import type { LocalGamePlatform } from "./localGamePlatform";
import type { NativeOfferReview } from "./nativeOfferReview";
import type { NativeClubDecisions } from "./nativeClubDecisions";
import type { NativeWeeklyAccounts } from "./nativeWeeklyAccounts";
import type { NativeFirstFriendly } from "./nativeFirstFriendly";
import type { NativeCareerLoad } from "./nativeCareerLoad";
import { ApiRequestError } from "../game/apiRequestError";

export type PlayerRequest = <T>(
  path: string,
  init?: RequestInit,
) => Promise<{ data: T }>;
export type LegacyPlayerGamePlatform = Readonly<{
  connection: "unconfigured" | "read-only";
  request: PlayerRequest;
  careerLoad?: NativeCareerLoad;
  firstFriendly?: NativeFirstFriendly;
  weeklyAccounts?: NativeWeeklyAccounts;
  clubDecisions?: NativeClubDecisions;
  offerReview?: NativeOfferReview;
}>;
export type PlayerGamePlatform =
  | LegacyPlayerGamePlatform
  | Readonly<{ connection: "local"; local: LocalGamePlatform }>;
export type InjectedPlayerRequest = (
  path: string,
  init?: RequestInit,
) => Promise<unknown>;

export const disconnectedPlayerGame: LegacyPlayerGamePlatform = Object.freeze({
  connection: "unconfigured",
  request: async () => {
    throw new ApiRequestError(
      503,
      "A verified game connection is not available in this build.",
    );
  },
});

const readRoutes = [
  /^\/auth\/me$/,
  /^\/career-setup$/,
  /^\/careers$/,
  /^\/careers\/[1-9]\d*$/,
  /^\/careers\/[1-9]\d*\/(economy|living-career)$/,
  /^\/careers\/[1-9]\d*\/football\/(club|squad|divisions|fixtures|calendar)$/,
  /^\/me\/credits$/,
  /^\/commerce\/(catalogue|chairmen)$/,
];

// Only explicit adapters can make reads; no native credential mechanism or mutation is enabled by this port.
export function createReadOnlyPlayerGame(
  request: InjectedPlayerRequest,
): LegacyPlayerGamePlatform {
  return Object.freeze({
    connection: "read-only",
    async request<T>(path: string, init?: RequestInit): Promise<{ data: T }> {
      const method = init?.method?.toUpperCase() ?? "GET";
      if (method !== "GET" || init?.body != null) {
        throw new ApiRequestError(
          403,
          "Changes are unavailable until the game connection and saved-state recovery are verified.",
        );
      }
      if (!readRoutes.some((route) => route.test(path))) {
        throw new ApiRequestError(
          403,
          "This request is not available in the read-only game connection.",
        );
      }
      const payload = await request(path, init);
      if (
        typeof payload !== "object" ||
        payload === null ||
        !("data" in payload)
      ) {
        throw new ApiRequestError(
          502,
          "The game connection returned an unreadable response.",
        );
      }
      return payload as { data: T };
    },
  });
}
