import { describe, expect, it, vi } from "vitest";
import {
  loadPresentationPreferences,
  presentationPreferencesKey,
  resolvedPresentationPreferences,
  savePresentationPreferences,
} from "./presentationPreferences";

describe("device-global presentation preferences", () => {
  it("uses system reduced motion only while no explicit choice exists", () => {
    const stored = loadPresentationPreferences({ getItem: () => null });
    expect(resolvedPresentationPreferences(stored, true).reducedMotion).toBe(
      true,
    );
    expect(
      resolvedPresentationPreferences({ ...stored, reducedMotion: false }, true)
        .reducedMotion,
    ).toBe(false);
    expect(stored.effects).toBe(false);
    expect(stored.crowd).toBe(false);
    expect(stored.music).toBe(false);
  });

  it("accepts only the exact versioned vocabulary", () => {
    const valid = {
      version: 1,
      speed: 3,
      camera: "follow",
      filter: "critical",
      textOnly: true,
      playerStyle: "classic",
      effects: true,
      crowd: false,
      music: false,
      largeText: true,
      reducedMotion: false,
    };
    expect(
      loadPresentationPreferences({ getItem: () => JSON.stringify(valid) }),
    ).toEqual(valid);
    for (const corrupt of [
      "{",
      JSON.stringify({ ...valid, version: 2 }),
      JSON.stringify({ ...valid, speed: 4 }),
      JSON.stringify({ ...valid, extra: true }),
    ])
      expect(
        loadPresentationPreferences({ getItem: () => corrupt }).speed,
      ).toBe(1);
  });

  it("falls back when storage is unavailable and never makes audio default-on", () => {
    const failed = loadPresentationPreferences({
      getItem: () => {
        throw new Error("unavailable");
      },
    });
    expect(failed).toMatchObject({ effects: false, crowd: false, music: false });
    const setItem = vi.fn(() => {
      throw new Error("full");
    });
    expect(() => savePresentationPreferences({ setItem }, failed)).not.toThrow();
    expect(setItem).toHaveBeenCalledWith(
      presentationPreferencesKey,
      expect.any(String),
    );
  });
});
