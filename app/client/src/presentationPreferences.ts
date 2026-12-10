export const presentationPreferencesKey =
  "the-gaffer:presentation-preferences:v1";

export type PresentationPreferences = {
  speed: 1 | 2 | 3 | 16;
  camera: "whole" | "follow";
  filter: "all" | "promising" | "major" | "critical";
  textOnly: boolean;
  playerStyle: "retro" | "classic";
  effects: boolean;
  crowd: boolean;
  music: boolean;
  largeText: boolean;
  reducedMotion: boolean;
};

export type StoredPresentationPreferences = Omit<
  PresentationPreferences,
  "reducedMotion"
> & {
  version: 1;
  reducedMotion: boolean | null;
};

export type UpdatePresentationPreferences = (
  patch: Partial<Omit<StoredPresentationPreferences, "version">>,
) => void;

const defaults: StoredPresentationPreferences = {
  version: 1,
  speed: 1,
  camera: "whole",
  filter: "all",
  textOnly: false,
  playerStyle: "retro",
  effects: false,
  crowd: false,
  music: false,
  largeText: false,
  reducedMotion: null,
};

function exactRecord(value: unknown): value is Record<string, unknown> {
  return (
    typeof value === "object" &&
    value !== null &&
    !Array.isArray(value) &&
    Object.keys(value).sort().join("|") ===
      Object.keys(defaults).sort().join("|")
  );
}

function valid(value: unknown): value is StoredPresentationPreferences {
  if (!exactRecord(value) || value.version !== 1) return false;
  return (
    [1, 2, 3, 16].includes(value.speed as number) &&
    ["whole", "follow"].includes(value.camera as string) &&
    ["all", "promising", "major", "critical"].includes(
      value.filter as string,
    ) &&
    ["retro", "classic"].includes(value.playerStyle as string) &&
    [
      value.textOnly,
      value.effects,
      value.crowd,
      value.music,
      value.largeText,
    ].every((item) => typeof item === "boolean") &&
    (typeof value.reducedMotion === "boolean" ||
      value.reducedMotion === null)
  );
}

export function loadPresentationPreferences(
  storage: Pick<Storage, "getItem">,
): StoredPresentationPreferences {
  try {
    const raw = storage.getItem(presentationPreferencesKey);
    if (raw === null) return { ...defaults };
    const parsed: unknown = JSON.parse(raw);
    return valid(parsed) ? parsed : { ...defaults };
  } catch {
    return { ...defaults };
  }
}

export function resolvedPresentationPreferences(
  stored: StoredPresentationPreferences,
  systemReducedMotion: boolean,
): PresentationPreferences {
  return {
    ...stored,
    reducedMotion: stored.reducedMotion ?? systemReducedMotion,
  };
}

export function savePresentationPreferences(
  storage: Pick<Storage, "setItem">,
  preferences: StoredPresentationPreferences,
) {
  try {
    storage.setItem(presentationPreferencesKey, JSON.stringify(preferences));
  } catch {
    // Presentation choices remain usable for this session when storage is unavailable.
  }
}
