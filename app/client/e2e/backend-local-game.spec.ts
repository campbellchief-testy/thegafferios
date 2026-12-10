import { test, expect, type Page } from "@playwright/test";
import { readFileSync } from "node:fs";
import { createHash } from "node:crypto";
type Stage = { id: string; reply: any };
let stages: Stage[];
test.beforeAll(() => {
  const bytes = readFileSync(new URL("./fixtures/backend-local061-public.json", import.meta.url));
  const provenance = JSON.parse(readFileSync(new URL("./fixtures/backend-local061-public.provenance.json", import.meta.url), "utf8"));
  expect(createHash("sha256").update(bytes).digest("hex")).toBe(provenance.fixture_sha256);
  expect(provenance.private_world_exported).toBe(false);
  const fixture = JSON.parse(bytes.toString()); expect(fixture.format).toBe("frontend061-native-public-v1"); stages = fixture.stages;
});
const actual = (id: string) => { const s = stages.find(s => s.id === id); if (!s) throw new Error(`Missing actual061 stage ${id}`); return s.reply; };
async function open(page: Page, initial: string, mode: "normal" | "required" | "unknown" = "normal") {
  await page.addInitScript(({ stages, initial, mode }) => {
    const w = window as any; w.__backend061 = { calls: [], legacyCalls: 0, failures: [] };
    const reply = (id: string) => { const s = stages.find((s: any) => s.id === id); if (!s) throw new Error(`No native stage ${id}`); return structuredClone(s.reply); };
    let phase = "initial";
    Object.defineProperty(w, "gafferLocal", { value: { version: 1, request: () => { w.__backend061.legacyCalls++; throw new Error("legacy writer must not run"); } } });
    Object.defineProperty(w, "gafferBackend061", { value: { version: 1, request: async (message: any) => {
      w.__backend061.calls.push(structuredClone(message));
      switch (message.action) {
        case "localLibrary": return reply(phase === "unknown" ? "retained-original-paid-load-pending-library" : initial);
        case "createLocalCareer": return reply("created-office-snapshot");
        case "saveLocalCareer": return reply("saved-office-snapshot");
        case "loadLocalCareer":
          if (mode === "unknown") { phase = "unknown"; return reply("uncommitted-load-unknown"); }
          return reply(mode === "required" ? "known-committed-nonOffice-view-unavailable" : "paid-loaded-office-snapshot");
        case "resumeLocalCareer": return reply(mode === "required" ? "free-resumed-required-step-library" : phase === "unknown" ? "retained-original-paid-load-pending-library" : "free-resumed-office");
        case "finishLocalPendingAction": phase = "finished"; return reply("finished-original-paid-load");
        default: w.__backend061.failures.push(message.action); throw new Error("Unwired backend action");
      }
    } } });
  }, { stages, initial, mode });
  await page.goto("/");
  await expect(page.getByText("Career disk library", { exact: true })).toBeVisible();
}
const observed = (page: Page) => page.evaluate(() => (window as any).__backend061);

test("new061 library paid load uses existing renderer once and never legacy writer", async ({ page }) => {
  await open(page, "two-career-library");
  const target = page.locator("article").filter({ has: page.getByRole("heading", { name: "QA061 Career", exact: true }) });
  await target.getByRole("button", { name: "Load career · 1 local credit", exact: true }).click();
  await expect(page.getByText("QA061 Native Club", { exact: true }).first()).toBeVisible();
  const calls = await observed(page);
  expect(calls.calls.filter((c: any) => c.action === "loadLocalCareer")).toHaveLength(1);
  expect(calls.legacyCalls).toBe(0); expect(calls.failures).toEqual([]);
  await expect(page.locator(".retro-app")).toBeVisible();
});
test("free Resume dispatches no paid load or gameplay", async ({ page }) => {
  await open(page, "loaded-current-library");
  await page.getByRole("button", { name: "Resume current career for free", exact: true }).click();
  await expect(page.locator(".retro-app")).toBeVisible();
  await expect.poll(async () => (await observed(page)).calls.filter((c: any) => c.action === "resumeLocalCareer").length).toBe(1);
  const calls = await observed(page); expect(calls.calls.filter((c: any) => /loadLocalCareer|play|process/.test(c.action))).toEqual([]);
});
test("known committed nonOffice load exposes free refresh and genuine required Library", async ({ page }) => {
  await open(page, "before-required-load-library", "required");
  const target = page.locator("article").filter({ has: page.getByRole("heading", { name: "QA061 Career", exact: true }) });
  await target.getByRole("button", { name: "Load career · 1 local credit", exact: true }).click();
  await expect(page.getByText(/game was saved but its view is unavailable/i)).toBeVisible();
  await page.getByRole("button", { name: "Refresh local saved state for free", exact: true }).click();
  await expect(page.getByText("The original saved instruction is unavailable; its inputs have been preserved.", { exact: true })).toBeVisible();
  const calls = await observed(page); expect(calls.calls.filter((c: any) => c.action === "loadLocalCareer")).toHaveLength(1);
  expect(calls.calls.filter((c: any) => c.action === "resumeLocalCareer")).toHaveLength(1);
  expect(calls.calls.filter((c: any) => c.action === "finishLocalPendingAction")).toHaveLength(0);
});
test("unknown outcome requires explicit fixed finish after free inspection", async ({ page }) => {
  await open(page, "loaded-current-library", "unknown");
  await page.locator("article").filter({ has: page.getByRole("heading", { name: "QA061 Second Career", exact: true }) }).getByRole("button", { name: "Load career · 1 local credit", exact: true }).click();
  await page.getByRole("button", { name: "Refresh local saved state for free", exact: true }).click();
  await expect(page.getByRole("button", { name: "Finish saved local action", exact: true })).toBeVisible();
  await page.getByRole("button", { name: "Finish saved local action", exact: true }).click();
  await expect.poll(async () => (await observed(page)).calls.filter((c: any) => c.action === "finishLocalPendingAction").length).toBe(1);
  const calls = await observed(page); expect(calls.calls.filter((c: any) => c.action === "loadLocalCareer")).toHaveLength(1);
});
test("present malformed061 refuses valid legacy fallback", async ({ page }) => {
  await page.addInitScript(() => {
    const w = window as any; w.__oldCalls = 0;
    Object.defineProperty(w, "gafferBackend061", { value: null });
    Object.defineProperty(w, "gafferLocal", { value: { version: 1, request: () => { w.__oldCalls++; throw new Error("legacy called"); } } });
  });
  await page.goto("/");
  await expect(page.getByRole("button", { name: /Load career · 1 local credit/ })).toHaveCount(0);
  expect(await page.evaluate(() => (window as any).__oldCalls)).toBe(0);
});
test("late foreign document reply disconnects instead of installing saved account", async ({ page }) => {
  await page.addInitScript(({ library }) => {
    const w = window as any;
    Object.defineProperty(w, "gafferBackend061", { value: { version: 1, request: async (message: any) => {
      const r = structuredClone(library); if (message.expectedViewEpoch !== undefined) r.value.viewEpoch = "foreign-late-document"; return r;
    } } });
  }, { library: actual("two-career-library") });
  await page.goto("/");
  await expect(page.getByText("Career disk library", { exact: true })).toBeVisible();
  await page.getByRole("button", { name: "Refresh local save room for free", exact: true }).click();
  await expect(page.getByRole("button", { name: "Load career · 1 local credit", exact: true })).toHaveCount(0);
});
