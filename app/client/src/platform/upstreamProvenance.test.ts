import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import provenance from "../../upstream.json";

const hash = (bytes: Buffer) =>
  createHash("sha256").update(bytes).digest("hex");
const runtimeFile = (path: string) =>
  new URL(`../game/${path}`, import.meta.url);
const sourceFile = (path: string) =>
  new URL(
    `../../../../docs/reference/web-2026-12-07/web/frontend/src/${path}`,
    import.meta.url,
  );

describe("captured player-client provenance", () => {
  it("identifies exactly the deliberate local integration, form and playback adaptations", () => {
    expect(
      provenance.files
        .filter((file) => file.status === "adapted")
        .map((file) => file.path),
    ).toEqual([
      "MatchViewer.tsx",
      "PlayerGame.css",
      "PlayerGame.tsx",
      "careerContinue.ts",
    ]);
  });

  it("preserves source hashes and verifies every runtime file against its declared current bytes", () => {
    for (const file of provenance.files) {
      expect(hash(readFileSync(sourceFile(file.path))), file.path).toBe(
        file.sha256,
      );
      expect(hash(readFileSync(runtimeFile(file.path))), file.path).toBe(
        file.runtime_sha256,
      );
      if (file.status === "unchanged")
        expect(file.runtime_sha256).toBe(file.sha256);
    }
  });

  it("verifies reused and explicitly adapted regression files", () => {
    for (const file of provenance.tests)
      expect(hash(readFileSync(runtimeFile(file.path))), file.path).toBe(
        "runtime_sha256" in file ? file.runtime_sha256 : file.sha256,
      );
  });

  it("removes hidden browser-cookie/fetch/Stripe paths from the adapted game entrypoint", () => {
    const adapted = readFileSync(runtimeFile("PlayerGame.tsx"), "utf-8");
    expect(adapted).not.toMatch(
      /\bfetch\s*\(|document\.cookie|window\.location\.assign|payment\/stripe|\/commerce\/orders/,
    );
    expect(adapted).not.toContain("acknowledgeSavedState");
  });
});
