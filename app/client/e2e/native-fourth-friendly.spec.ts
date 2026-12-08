import { expect, test, type Page } from "@playwright/test";
const calls = (page: Page) =>
  page.evaluate(
    () =>
      (
        window as unknown as {
          __fourthFriendlyCalls: Record<string, unknown>[];
        }
      ).__fourthFriendlyCalls,
  );
async function office12(page: Page, mode: string) {
  await page.goto(`/e2e/native-fourth-friendly.html?mode=${mode}`);
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await page
    .getByRole("button", { name: "Resume saved weekly accounts", exact: true })
    .click();
  await expect(
    page.getByRole("heading", { name: "Cash-flow report", exact: true }),
  ).toBeVisible();
  await page.locator("#next-required-step-button-top").click();
  await expect(
    page.getByRole("heading", {
      name: "Moves around the leagues",
      exact: true,
    }),
  ).toBeVisible();
  await page.locator("#next-required-step-button-top").click();
  await expect(
    page.getByRole("heading", { name: "Manager's office", exact: true }),
  ).toBeVisible();
}
for (const mode of ["normal", "explicit-false", "corrupt-true"]) {
  test(`${mode}: genuine stage12 offers block Continue and direct fourth preview without fake review or dispatch`, async ({
    page,
  }) => {
    await office12(page, mode);
    await expect(page.locator("#next-required-step-button-top")).toHaveText(
      "TRANSFER INBOX REVIEW UNAVAILABLE",
    );
    await expect(page.locator("#next-required-step-button-top")).toBeDisabled();
    await page
      .getByRole("button", { name: "3 Pick team", exact: true })
      .click();
    await page
      .getByRole("button", { name: "ASSISTANT TEAM ADVICE", exact: true })
      .click();
    await page.getByRole("button", { name: "PLAY MATCH", exact: true }).click();
    await expect(
      page.getByText(
        "Transfer inbox review is unavailable in this build. Review all pending offers before preparing the fourth friendly.",
        { exact: true },
      ),
    ).toBeVisible();
    await expect(
      page.getByRole("button", { name: "NEXT >> LINE UPS >>", exact: true }),
    ).toHaveCount(0);
    expect(
      (await calls(page)).some(
        (m) =>
          String(m.action).startsWith("begin") ||
          (m.method && m.method !== "GET"),
      ),
    ).toBe(false);
    await page.getByRole("button", { name: "9 Market", exact: true }).click();
    await page
      .getByRole("button", { name: /Weekly transfer inbox|Offers/i })
      .first()
      .click();
    await expect(
      page.getByRole("button", {
        name: "OFFER REVIEW UNAVAILABLE",
        exact: true,
      }),
    ).toBeDisabled();
    expect(
      (await calls(page)).some((m) => String(m.action).startsWith("begin")),
    ).toBe(false);
  });
}
test("actual standalone fourth compact result is explicit free recovery, not a supported review-to-fourth path", async ({
  page,
}) => {
  await page.goto("/e2e/native-fourth-friendly.html?mode=compact");
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await page
    .getByRole("button", { name: "Check saved match", exact: true })
    .click();
  expect(
    (await calls(page)).some((m) => m.action === "confirmMatchReceipt"),
  ).toBe(false);
  await page
    .getByRole("button", { name: "View saved result", exact: true })
    .click();
  await expect(
    page.getByRole("region", { name: "Saved match summary", exact: true }),
  ).toContainText("Sparta Prague 3–2 My Club");
  await expect(page.locator(".retro-stadium")).toHaveCount(0);
  expect(
    (await calls(page)).some((m) => String(m.action).startsWith("begin")),
  ).toBe(false);
});
