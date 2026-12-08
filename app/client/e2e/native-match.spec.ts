import { readFileSync } from "node:fs";
const navigation = JSON.parse(
  readFileSync(
    new URL("./fixtures/native-navigation-public.json", import.meta.url),
    "utf8",
  ),
);
import { expect, test, type Page } from "@playwright/test";
const actions = (page: Page) =>
  page.evaluate(() =>
    (
      window as unknown as { __nativeMatchCalls: { action: string }[] }
    ).__nativeMatchCalls.map((m) => m.action),
  );
async function office(page: Page, mode = "full") {
  await page.goto(`/e2e/native-match.html?mode=${mode}`);
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await expect(
    page.getByRole("heading", { name: "Manager's office", exact: true }),
  ).toBeVisible();
}
async function kickoff(page: Page, doubleTap = false) {
  await page
    .getByRole("button", { name: /pick team/i })
    .first()
    .click();
  await page
    .getByRole("button", { name: "PLAY MATCH", exact: true })
    .first()
    .click();
  await page
    .getByRole("button", { name: "NEXT → MATCH PREVIEW", exact: true })
    .click();
  const submit = page.getByRole("button", {
    name: "NEXT >> LINE UPS >>",
    exact: true,
  });
  if (doubleTap)
    await submit.evaluate((button) => {
      (button as HTMLButtonElement).click();
      (button as HTMLButtonElement).click();
    });
  else await submit.click();
}

test("one explicit firstfriendly kickoff enters existing lineups and actual Retro renderer", async ({
  page,
}) => {
  await office(page);
  expect(await actions(page)).not.toContain("beginFirstFriendly");
  await kickoff(page, true);
  await expect(page.locator(".lineup-start-match")).toBeVisible();
  expect(
    (await actions(page)).filter((a) => a === "beginFirstFriendly"),
  ).toHaveLength(1);
  expect(
    (await actions(page)).filter((a) => a === "resumeMatchWithoutSubmission"),
  ).toHaveLength(1);
  await page.locator(".lineup-start-match").click();
  await expect(page.locator(".retro-stadium").first()).toBeVisible();
});

test("unknown kickoff requires Check then View and never resubmits", async ({
  page,
}) => {
  await office(page, "unknown");
  await kickoff(page);
  await page
    .getByRole("button", { name: "Check saved match", exact: true })
    .click();
  await expect(
    page.getByRole("button", { name: "View saved result", exact: true }),
  ).toBeVisible();
  expect(await actions(page)).not.toContain("confirmMatchReceipt");
  expect(await actions(page)).not.toContain("resumeMatchWithoutSubmission");
  await page
    .getByRole("button", { name: "View saved result", exact: true })
    .click();
  await expect(page.locator(".lineup-start-match")).toBeVisible();
  expect(
    (await actions(page)).filter((a) => a === "beginFirstFriendly"),
  ).toHaveLength(1);
});

test("compact saved result is labelled score/commentary and never a replay", async ({
  page,
}) => {
  await office(page, "compact");
  await kickoff(page);
  await page
    .getByRole("button", { name: "Check saved match", exact: true })
    .click();
  await page
    .getByRole("button", { name: "View saved result", exact: true })
    .click();
  await expect(
    page.getByRole("region", { name: "Saved match summary", exact: true }),
  ).toBeVisible();
  await expect(
    page.getByText(
      "The original highlight replay is unavailable. This is the saved score and commentary.",
    ),
  ).toBeVisible();
  await expect(page.locator(".lineup-start-match")).toHaveCount(0);
  await expect(page.locator(".retro-stadium")).toHaveCount(0);
});

test("committed match with failed free reads offers free Resume without hidden retry", async ({
  page,
}) => {
  await office(page, "freefail");
  await kickoff(page);
  await expect(
    page.getByText(
      "Free match reads unavailable. Resume saved match for free.",
    ),
  ).toBeVisible();
  expect(
    (await actions(page)).filter((a) => a === "resumeMatchWithoutSubmission"),
  ).toHaveLength(1);
  await page
    .getByRole("button", { name: "Resume saved match", exact: true })
    .click();
  await expect
    .poll(
      async () =>
        (await actions(page)).filter(
          (a) => a === "resumeMatchWithoutSubmission",
        ).length,
    )
    .toBe(2);
  expect(
    (await actions(page)).filter((a) => a === "beginFirstFriendly"),
  ).toHaveLength(1);
  await expect(page.locator(".lineup-start-match")).toHaveCount(0);
});

test("version race cannot present a mixed model or replay", async ({
  page,
}) => {
  await office(page, "versionrace");
  await kickoff(page);
  await expect(
    page.getByText(/Career changed\. Resume saved career again/),
  ).toBeVisible();
  await expect(page.locator(".lineup-start-match")).toHaveCount(0);
  expect(
    (await actions(page)).filter((a) => a === "beginFirstFriendly"),
  ).toHaveLength(1);
});

test("restored confirmed journal never borrows kickoff authority and uses explicit compact resume", async ({
  page,
}) => {
  await office(page, "restored");
  await expect(
    page.getByRole("button", { name: "Resume saved match", exact: true }),
  ).toBeVisible();
  expect(await actions(page)).not.toContain("beginFirstFriendly");
  expect(await actions(page)).not.toContain("resumeMatchWithoutSubmission");
  await page
    .getByRole("button", { name: "Resume saved match", exact: true })
    .click();
  await expect(
    page.getByRole("region", { name: "Saved match summary", exact: true }),
  ).toBeVisible();
  expect(await actions(page)).not.toContain("beginFirstFriendly");
});

test("failed latest receipt stays unresolved without confirmation or replay", async ({
  page,
}) => {
  await office(page, "receiptfail");
  await kickoff(page);
  await page
    .getByRole("button", { name: "Check saved match", exact: true })
    .click();
  await expect(
    page.getByText(/match action could not be verified/),
  ).toBeVisible();
  await expect(
    page.getByRole("button", { name: "View saved result", exact: true }),
  ).toHaveCount(0);
  expect(await actions(page)).not.toContain("confirmMatchReceipt");
  expect(await actions(page)).not.toContain("resumeMatchWithoutSubmission");
});

for (const mode of ["epoch", "view"]) {
  test(`${mode} changes during begin revoke the original click before resume`, async ({
    page,
  }) => {
    await office(page, mode);
    await kickoff(page);
    if (mode === "epoch")
      await expect(
        page.getByRole("heading", { name: "Game connection", exact: true }),
      ).toBeVisible();
    else
      await expect(
        page.getByRole("button", {
          name: "Refresh saved match status",
          exact: true,
        }),
      ).toBeVisible();
    expect(
      (await actions(page)).filter((a) => a === "beginFirstFriendly"),
    ).toHaveLength(1);
    expect(await actions(page)).not.toContain("resumeMatchWithoutSubmission");
    await expect(page.locator(".lineup-start-match")).toHaveCount(0);
  });
}

test("restored unknown match with empty weekly stage reaches explicit Check and View without dispatch", async ({
  page,
}) => {
  await office(page, "restored-unknown");
  await expect(page.locator("#next-required-step-button-top")).toHaveText(
    "CHECK SAVED MATCH →",
  );
  await expect(
    page.getByRole("button", { name: "Check saved match", exact: true }),
  ).toBeVisible();
  expect(await actions(page)).not.toContain("beginFirstFriendly");
  expect(await actions(page)).not.toContain("beginWeeklyAccounts");
  await page
    .getByRole("button", { name: "Check saved match", exact: true })
    .click();
  await expect(
    page.getByRole("button", { name: "View saved result", exact: true }),
  ).toBeVisible();
  expect(await actions(page)).not.toContain("confirmMatchReceipt");
  expect(await actions(page)).not.toContain("beginFirstFriendly");
  expect(await actions(page)).not.toContain("beginWeeklyAccounts");
});

test("actual FIX-J02 pending offer cannot block Continue to supported firstfriendly kickoff", async ({
  page,
}) => {
  expect(navigation.before["/careers/1"].career.version).toBe(2);
  expect(
    navigation.before["/careers/1/economy"].incoming_offers.filter(
      (offer) =>
        offer.status === "pending" && !("reviewed" in offer && offer.reviewed),
    ).length,
  ).toBeGreaterThan(0);
  await office(page, "navigation");
  await expect(page.locator("#next-required-step-button-top")).toHaveText(
    "CONTINUE · PREPARE NEXT MATCH →",
  );
  await page.locator("#next-required-step-button-top").click();
  await expect(
    page.getByRole("heading", {
      name: "Team selection & tactics",
      exact: true,
    }),
  ).toBeVisible();
  await expect(page.locator("#next-required-step-button-top")).toBeEnabled();
  await expect(page.locator("#next-required-step-button-top")).toHaveText(
    "CONTINUE · PLAY NEXT MATCH →",
  );
  await page.locator("#next-required-step-button-top").click();
  await page
    .getByRole("button", { name: "NEXT → MATCH PREVIEW", exact: true })
    .click();
  expect(await actions(page)).not.toContain("beginFirstFriendly");
  await page
    .getByRole("button", { name: "NEXT >> LINE UPS >>", exact: true })
    .click();
  await expect(
    page.getByRole("button", { name: "Check saved match", exact: true }),
  ).toBeVisible();
  expect(
    (await actions(page)).filter((action) => action === "beginFirstFriendly"),
  ).toHaveLength(1);
  expect(
    (await actions(page)).some((action) =>
      ["beginWeeklyAccounts", "beginClubDecision", "beginCareerLoad"].includes(
        action,
      ),
    ),
  ).toBe(false);
});

test("unsupported transfer offer review stays disabled without changing pending offers", async ({
  page,
}) => {
  await office(page, "navigation");
  await page.getByRole("button", { name: "9 Market", exact: true }).click();
  await page.getByRole("button", { name: "OFFERS", exact: true }).click();
  await expect(
    page.getByRole("button", { name: "OFFER REVIEW UNAVAILABLE", exact: true }),
  ).toBeDisabled();
  await expect(
    page.getByText(
      "Transfer inbox review is unavailable in this build. No offer has been accepted or reviewed.",
      { exact: true },
    ),
  ).toBeVisible();
  await expect(page.locator("#next-required-step-button-top")).toHaveText(
    "CONTINUE · PREPARE NEXT MATCH →",
  );
  expect(
    (await actions(page)).some((action) => action.startsWith("begin")),
  ).toBe(false);
});
