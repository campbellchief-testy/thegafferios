import { expect, test } from "@playwright/test";

test("default game entry is disconnected and sends no credentials or career request", async ({
  page,
}) => {
  const apiRequests: string[] = [];
  page.on("request", (request) => {
    if (request.url().includes("/api/v1/")) apiRequests.push(request.url());
  });
  await page.goto("/");
  await expect(
    page.getByRole("heading", { name: "Game connection", exact: true }),
  ).toBeVisible();
  await expect(
    page.getByText(
      /No account credentials or saved-career changes will be sent/,
    ),
  ).toBeVisible();
  await expect(page.locator('input[type="password"]')).toHaveCount(0);
  await page.getByRole("button", { name: "Read the game manual" }).click();
  await expect(
    page.getByRole("heading", { name: "The Gaffer user manual" }),
  ).toBeVisible();
  await page.getByLabel("SEARCH THE MANUAL").fill("shortlist");
  await expect(page.getByText(/save up to six targets/)).toBeVisible();
  expect(apiRequests).toEqual([]);
});

test("actual PlayerGame renders its save room and guards an unadapted load before provider invocation", async ({
  page,
}) => {
  await page.goto("/e2e/player-game.html");
  await expect(
    page.getByRole("heading", { name: "Saved careers", exact: true }),
  ).toBeVisible();
  await expect(
    page.getByRole("heading", { name: "API fixture career", exact: true }),
  ).toBeVisible();
  await page.getByRole("button", { name: "LOAD", exact: true }).click();
  await expect(
    page.getByText(
      "The career could not be loaded. Your save has not changed.",
    ),
  ).toBeVisible();
  const calls = await page.evaluate(
    () =>
      (
        window as unknown as {
          __playerFixtureCalls: { path: string; method: string }[];
        }
      ).__playerFixtureCalls,
  );
  expect(calls.every((call) => call.method === "GET")).toBe(true);
  expect(calls.some((call) => call.path.endsWith("/loads"))).toBe(false);
});

test("native Store denies Stripe checkout and mount-return handlers even with an enabled web catalogue", async ({
  page,
}) => {
  await page.goto("/e2e/player-game.html?payment-return=1");
  await expect(
    page.getByRole("heading", { name: "Store", exact: true }),
  ).toBeVisible();
  await expect(
    page.getByRole("button", { name: "APPLE PURCHASES UNAVAILABLE" }),
  ).toBeDisabled();
  await expect(
    page.getByText(/Prices below are web reference prices/),
  ).toBeVisible();
  const calls = await page.evaluate(
    () =>
      (
        window as unknown as {
          __playerFixtureCalls: { path: string; method: string }[];
        }
      ).__playerFixtureCalls,
  );
  expect(calls.some((call) => call.path.startsWith("/commerce/orders"))).toBe(
    false,
  );
  expect(calls.every((call) => call.method === "GET")).toBe(true);
  await expect(page).toHaveURL(/payment\/stripe\/return\?order_id=101/);
});
