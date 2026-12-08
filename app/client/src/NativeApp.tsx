import { useEffect, useState } from "react";
import App from "./App";
import {
  createLocalGamePlatform,
  localBridge,
} from "./platform/localGamePlatform";
import {
  disconnectedPlayerGame,
  type PlayerGamePlatform,
} from "./platform/playerGamePlatform";
declare global {
  interface Window {
    readonly gafferLocal?: unknown;
  }
}
export default function NativeApp() {
  const [platform, setPlatform] = useState<PlayerGamePlatform>(
    disconnectedPlayerGame,
  );
  const [generation, setGeneration] = useState(0);
  useEffect(() => {
    let active = true;
    const bridge = localBridge(window.gafferLocal);
    if (!bridge) return;
    const local = createLocalGamePlatform(bridge, () => {
      if (active) {
        setPlatform(disconnectedPlayerGame);
        setGeneration((n) => n + 1);
      }
    });
    setPlatform({ connection: "local", local });
    return () => {
      active = false;
    };
  }, []);
  return <App key={generation} platform={platform} />;
}
