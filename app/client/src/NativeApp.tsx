import { useEffect, useState } from "react";
import App from "./App";
import {
  createLocalGamePlatform,
  localBridge,
} from "./platform/localGamePlatform";
import { backendLocalBridge, createBackendLocalGamePlatform } from "./platform/backendLocalGamePlatform";
import {
  disconnectedPlayerGame,
  type PlayerGamePlatform,
} from "./platform/playerGamePlatform";
declare global {
  interface Window {
    readonly gafferLocal?: unknown;
    readonly gafferBackend061?: unknown;
  }
}
export default function NativeApp() {
  const [platform, setPlatform] = useState<PlayerGamePlatform>(
    disconnectedPlayerGame,
  );
  const [generation, setGeneration] = useState(0);
  useEffect(() => {
    let active = true;
    const backendPresent = "gafferBackend061" in window;
    const bridge = backendPresent ? backendLocalBridge(window.gafferBackend061) : localBridge(window.gafferLocal);
    if (!bridge) return;
    const create = backendPresent ? createBackendLocalGamePlatform : createLocalGamePlatform;
    const local = create(bridge, () => {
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
