import { useEffect, useState } from "react";
import App from "./App";
import { nativeBridge, createNativeReadSession } from "./platform/nativeReadSession";
import { disconnectedPlayerGame, type PlayerGamePlatform } from "./platform/playerGamePlatform";

declare global { interface Window { readonly gafferNative?: unknown } }

export default function NativeApp() {
  const [platform, setPlatform] = useState<PlayerGamePlatform>(disconnectedPlayerGame);
  useEffect(() => {
    let active = true;
    const bridge = nativeBridge(window.gafferNative);
    if (!bridge) return;
    const session = createNativeReadSession(bridge, (state) => {
      if (active && (!state.account || state.uncertainAuthentication)) setPlatform(disconnectedPlayerGame);
    });
    void session.current().then((state) => {
      if (active && state.account && !state.uncertainAuthentication) setPlatform(session.platform);
    }).catch(() => { if (active) setPlatform(disconnectedPlayerGame); });
    return () => { active = false; };
  }, []);
  return <App key={platform.connection} platform={platform} />;
}
