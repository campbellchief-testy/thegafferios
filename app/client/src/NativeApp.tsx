import { createNativeOfferReview } from "./platform/nativeOfferReview";
import { useEffect, useState } from "react";
import App from "./App";
import { createNativeClubDecisions } from "./platform/nativeClubDecisions";
import { createNativeWeeklyAccounts } from "./platform/nativeWeeklyAccounts";
import { createNativeFirstFriendly } from "./platform/nativeFirstFriendly";
import { createNativeCareerLoad } from "./platform/nativeCareerLoad";
import {
  nativeBridge,
  createNativeReadSession,
} from "./platform/nativeReadSession";
import {
  disconnectedPlayerGame,
  type PlayerGamePlatform,
} from "./platform/playerGamePlatform";

declare global {
  interface Window {
    readonly gafferNative?: unknown;
  }
}

export default function NativeApp() {
  const [platform, setPlatform] = useState<PlayerGamePlatform>(
    disconnectedPlayerGame,
  );
  useEffect(() => {
    let active = true;
    let owner: string | undefined;
    const bridge = nativeBridge(window.gafferNative);
    if (!bridge) return;
    const session = createNativeReadSession(bridge, (state) => {
      if (
        active &&
        (!state.account ||
          state.uncertainAuthentication ||
          (owner !== undefined &&
            owner !== `${state.account.id}:${state.epoch}`))
      )
        setPlatform(disconnectedPlayerGame);
    });
    void session
      .current()
      .then((state) => {
        if (active && state.account && !state.uncertainAuthentication) {
          owner = `${state.account.id}:${state.epoch}`;
          setPlatform({
            ...session.platform,
            careerLoad: createNativeCareerLoad(bridge, session.current, state),
            offerReview: createNativeOfferReview(
              bridge,
              session.current,
              state,
            ),
            clubDecisions: createNativeClubDecisions(
              bridge,
              session.current,
              state,
            ),
            weeklyAccounts: createNativeWeeklyAccounts(
              bridge,
              session.current,
              state,
            ),
            firstFriendly: createNativeFirstFriendly(
              bridge,
              session.current,
              state,
            ),
          });
        }
      })
      .catch(() => {
        if (active) setPlatform(disconnectedPlayerGame);
      });
    return () => {
      active = false;
    };
  }, []);
  return (
    <App
      key={platform.careerLoad?.storageScope ?? platform.connection}
      platform={platform}
    />
  );
}
