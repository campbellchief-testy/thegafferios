import { expect, test } from "@playwright/test";

for (const width of [320, 402]) {
  test(`manual query remains readable and contained at ${width}px`, async ({ page }) => {
    await page.setViewportSize({ width, height: 820 });
    await page.goto("/");
    await page.getByRole("button", { name: "Read the game manual" }).click();
    const input = page.getByLabel("SEARCH THE MANUAL");
    expect(await input.evaluate((node) => parseFloat(getComputedStyle(node).fontSize))).toBeGreaterThanOrEqual(16);
    expect(await input.evaluate((node) => getComputedStyle(node).fontFamily)).toMatch(/Courier|monospace/);
    await input.fill("transfers");
    await expect(input).toHaveValue("transfers");
    await expect(page.locator(".manual-page").getByRole("heading", { name: "Transfers and Contracts", exact: true })).toBeVisible();
    await page.getByRole("button", { name: "CLEAR SEARCH", exact: true }).click();
    await input.pressSequentially("transfers");
    await expect(input).toHaveValue("transfers");
    await expect(page.locator(".manual-page").getByRole("heading", { name: "Transfers and Contracts", exact: true })).toBeVisible();
    expect(await page.evaluate(() => document.documentElement.scrollWidth <= document.documentElement.clientWidth)).toBe(true);
    const viewport = await page.locator('meta[name="viewport"]').getAttribute("content");
    expect(viewport).not.toMatch(/user-scalable\s*=\s*no|maximum-scale\s*=/i);
    await page.getByRole("button", { name: "Return to game", exact: true }).click();
    await expect(page.getByRole("heading", { name: "Game connection", exact: true })).toBeVisible();
    expect(await page.evaluate(() => document.documentElement.scrollWidth <= document.documentElement.clientWidth)).toBe(true);
  });
}
