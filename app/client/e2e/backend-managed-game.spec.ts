import { test, expect, type Page } from "@playwright/test";
import { readFileSync } from "node:fs";
import { createHash } from "node:crypto";
type Stage = { id: string; reply: any };
let stages: Stage[];
function inflate(capture: any): Stage[] {
  expect(typeof capture.fragments).toBe("object");
  return capture.stages.map((row: any) => {
    if (!row.reply.valueRefs) return row;
    const value = Object.fromEntries(Object.entries(row.reply.valueRefs).map(([key, hash]) => {
      expect(hash).toMatch(/^[0-9a-f]{64}$/); expect(capture.fragments).toHaveProperty(hash as string);
      return [key, capture.fragments[hash as string]];
    }));
    return { id: row.id, reply: { kind: row.reply.kind, value } };
  });
}
test.beforeAll(() => {
  const bytes = readFileSync(new URL("./fixtures/backend-managed064-public.json", import.meta.url));
  const provenance = JSON.parse(readFileSync(new URL("./fixtures/backend-managed064-provenance.json", import.meta.url), "utf8"));
  expect(bytes.length).toBeLessThanOrEqual(32 * 1024 * 1024);
  expect(createHash("sha256").update(bytes).digest("hex")).toBe(provenance.fixture_sha256);
  expect(provenance.private_world_exported).toBe(false);
  expect(provenance.owned_final_or_neutral_acceptance).toBe(false);
  const capture = JSON.parse(bytes.toString()); expect(capture.format).toBe("frontend064-native-public-v2"); stages = inflate(capture);
});
async function open(page: Page, resume = "office", unknown = false) {
  await page.addInitScript(({ stages, resume, unknown }) => {
    const w = window as any; w.__managed064 = { calls: [], legacyCalls: 0, errors: [], unexpectedFetches: [] };
    const reply = (id: string) => { const row = stages.find((s: any) => s.id === id); if (!row) throw new Error(`Missing genuine064 ${id}`); return structuredClone(row.reply); };
    let pending = false;
    Object.defineProperty(w, "gafferLocal", { value: { version: 1, request: () => { w.__managed064.legacyCalls++; throw new Error("Legacy writer invoked"); } } });
    Object.defineProperty(w, "gafferBackend061", { value: { version: 2, request: async (m: any) => {
      w.__managed064.calls.push(structuredClone(m));
      switch (m.action) {
        case "localLibrary": return reply(pending ? "original-pending-library" : "current-library");
        case "resumeLocalCareer": return reply(pending ? "original-pending-library" : resume);
        case "localTeamAdvice": return reply("advice");
        case "playLocalMatch": return reply("match");
        case "processLocalWeekly": return reply("weekly");
        case "acknowledgeLocalWeekly": return reply("ack");
        case "keepLocalOffersOpen": return reply("offers-reviewed");
        case "saveLocalCareer": if (unknown) { pending = true; return reply("save-unknown"); } break;
        case "finishLocalPendingAction": pending = false; return reply("original-finished");
      }
      w.__managed064.errors.push(m.action); throw new Error("Uncaptured native action");
    } } });
    const originalFetch = w.fetch.bind(w);
    w.fetch = (...args: any[]) => { const u = String(args[0]); if (/\/api\//.test(u)) { w.__managed064.unexpectedFetches.push(u); throw new Error("Gameplay HTTP is forbidden"); } return originalFetch(...args); };
  }, { stages, resume, unknown });
  await page.goto("/");
  await page.getByRole("button", { name: "Resume current career for free", exact: true }).click();
  await expect(page.locator(".retro-app")).toBeVisible();
}
const state = (page: Page) => page.evaluate(() => (window as any).__managed064);
async function advanceUntil(page: Page, action: string, maximum = 8) {
  for (let i = 0; i < maximum; i++) {
    if ((await state(page)).calls.some((m: any) => m.action === action)) return;
    const next = page.locator("#next-required-step-button-top"); await expect(next).toBeVisible(); await expect(next).toBeEnabled(); await next.click();
  }
  await expect.poll(async () => (await state(page)).calls.filter((m: any) => m.action === action).length).toBe(1);
}
test("schema2 advice and general match keep the actual renderer and require explicit weekly then ACK", async ({ page }) => {
  test.setTimeout(90_000);
  await open(page); await page.getByRole("button", { name: /^3.*team/i }).click();
  await page.getByRole("button", { name: "ASSISTANT TEAM ADVICE", exact: true }).click();
  await page.getByRole("combobox", { name: "RESULT TYPE", exact: true }).selectOption("instant");
  await page.getByRole("button", { name: "PLAY MATCH", exact: true }).click();
  await page.getByRole("button", { name: "NEXT >> MATCH >>", exact: true }).click();
  await expect(page.getByRole("region", { name: "Instant result summary" })).toBeVisible();
  let s = await state(page);
  expect(s.calls.filter((m: any) => m.action === "playLocalMatch")).toHaveLength(1);
  expect(s.calls.filter((m: any) => /playLocalFirstFriendly|playLocalNextFriendly|processLocalWeekly|acknowledgeLocalWeekly/.test(m.action))).toEqual([]);
  await page.clock.install(); await page.clock.fastForward(20_000);
  expect((await state(page)).calls.filter((m: any) => /processLocalWeekly|acknowledgeLocalWeekly/.test(m.action))).toEqual([]);
  await advanceUntil(page, "processLocalWeekly");
  await expect(page.getByText("THE GAFFER · WEEKLY ACCOUNTS", { exact: true })).toBeVisible();
  expect((await state(page)).calls.filter((m: any) => m.action === "acknowledgeLocalWeekly")).toHaveLength(0);
  await advanceUntil(page, "acknowledgeLocalWeekly");
  s = await state(page);
  expect(s.calls.filter((m: any) => m.action === "processLocalWeekly")).toHaveLength(1);
  expect(s.calls.filter((m: any) => m.action === "acknowledgeLocalWeekly")).toHaveLength(1);
  expect(s.legacyCalls).toBe(0); expect(s.errors).toEqual([]); expect(s.unexpectedFetches).toEqual([]);
  for (const m of s.calls) for (const key of ["source_match", "source_weekly", "world", "seed", "operationID"]) expect(m).not.toHaveProperty(key);
});
test("genuine weekly Resume renders accounts without automatic settlement or ACK", async ({ page }) => {
  await open(page, "weekly"); await expect(page.getByText("THE GAFFER · WEEKLY ACCOUNTS", { exact: true })).toBeVisible();
  await page.clock.install(); await page.clock.fastForward(30_000); await page.keyboard.press("Space");
  const s = await state(page); expect(s.calls.map((m: any) => m.action)).toEqual(["localLibrary", "resumeLocalCareer"]); expect(s.legacyCalls).toBe(0);
});
test("genuine required-choice snapshot does not masquerade as a ready match", async ({ page }) => {
  await open(page, "ack"); await page.locator("#next-required-step-button-top").click();
  const keep = page.getByRole("button", { name: "Keep offers open & return to office", exact: true });
  await expect(keep).toBeVisible(); await keep.click();
  await expect.poll(async () => (await state(page)).calls.filter((m: any) => m.action === "keepLocalOffersOpen").length).toBe(1);
  const s = await state(page); expect(s.calls.filter((m: any) => /playLocalMatch|processLocalWeekly|acknowledgeLocalWeekly/.test(m.action))).toEqual([]); expect(s.legacyCalls).toBe(0);
});
test("malformed present v2 never falls back to a legacy writer", async ({ page }) => {
  await page.addInitScript(() => { const w = window as any; w.__legacy064 = 0; Object.defineProperty(w, "gafferBackend061", { value: { version: 2, request: "malformed" } }); Object.defineProperty(w, "gafferLocal", { value: { version: 1, request: () => { w.__legacy064++; throw new Error("legacy"); } } }); });
  await page.goto("/"); await expect(page.getByRole("button", { name: /Load career · 1 local credit/ })).toHaveCount(0);
  expect(await page.evaluate(() => (window as any).__legacy064)).toBe(0);
});
test("malformed schema2 public body fails closed instead of rendering schema1", async ({ page }) => {
  await page.addInitScript(({ stages }) => { const w = window as any; let calls = 0; Object.defineProperty(w, "gafferBackend061", { value: { version: 2, request: async () => { calls++; if (calls === 1) return structuredClone(stages.find((s: any) => s.id === "current-library")!.reply); return { kind: "snapshot", value: { schemaVersion: 2 } }; } } }); }, { stages });
  await page.goto("/"); await page.getByRole("button", { name: "Resume current career for free", exact: true }).click();
  await expect(page.getByRole("heading", { name: "Saved careers", exact: true })).toBeVisible();
  await expect(page.getByRole("heading", { name: "Liverpool", exact: true })).toHaveCount(0);
  await expect(page.getByRole("status")).toContainText("The local game is unavailable");
});
