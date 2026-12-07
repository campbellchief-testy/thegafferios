import { expect, test } from "@playwright/test";

test("foundation states remain readable and dossier returns keyboard focus", async ({ page }) => {
  await page.goto("/?preview=1");
  await expect(page.getByRole("heading", { name: "The Gaffer", exact: true })).toBeVisible();
  await page.getByLabel("Preview state").selectOption("Saving");
  await expect(page.getByRole("button", { name: "Review selection" })).toBeDisabled();
  await page.getByLabel("Preview state").selectOption("Stale");
  await expect(page.getByText("This career has changed. Refresh the saved career before continuing.")).toBeVisible();
  await page.getByRole("button", { name: "View player" }).click();
  await expect(page.getByRole("dialog")).toBeVisible();
  await expect(page.getByRole("button", { name: "Close", exact: true })).toBeFocused();
  await page.keyboard.press("Escape");
  await expect(page.getByRole("dialog")).toHaveCount(0);
  await expect(page.getByRole("button", { name: "View player" })).toBeFocused();
  await page.getByRole("button", { name: "View player" }).click();
  await page.getByRole("button", { name: "Close", exact: true }).click();
  await expect(page.getByRole("dialog")).toHaveCount(0);
  await expect(page.getByRole("button", { name: "View player" })).toBeFocused();
  await page.getByRole("button", { name: "View player" }).click();
  await page.locator(".foundation-dialog-backdrop").click({ position: { x: 4, y: 4 } });
  await expect(page.getByRole("dialog")).toHaveCount(0);
  await expect(page.getByRole("button", { name: "View player" })).toBeFocused();
});

test("actual immutable report renders retro players without sending career commands", async ({ page }) => {
  const commands: string[] = [];
  page.on("request", (request) => { if (["POST", "PATCH", "PUT", "DELETE"].includes(request.method())) commands.push(request.url()); });
  await page.goto("/?preview=1");
  await page.getByRole("button", { name: "2 Match replay" }).click();
  await expect(page.getByLabel("Reference match")).toHaveValue("seed-36896");
  await expect(page.locator(".pixel-pitch .retro-match-player")).toHaveCount(22);
  await expect(page.locator(".retro-stadium")).toBeVisible();
  await expect(page.getByText("Reference preview · saved careers are not changed.")).toBeVisible();
  expect(commands).toEqual([]);
});
