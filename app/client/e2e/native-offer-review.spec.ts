import { expect, test, type Page } from "@playwright/test";
import { readFileSync } from "node:fs";
const fixture = JSON.parse(
  readFileSync(
    new URL("./fixtures/native-offer-review-public.json", import.meta.url),
    "utf8",
  ),
);
const calls = (page: Page) =>
  page.evaluate(
    () =>
      (window as unknown as { __offerReviewCalls: Record<string, unknown>[] })
        .__offerReviewCalls,
  );
async function returnOffice(page: Page, transfers: number) {
  await page.locator("#next-required-step-button-top").click();
  if (transfers > 0) {
    await expect(
      page.getByRole("heading", {
        name: "Moves around the leagues",
        exact: true,
      }),
    ).toBeVisible();
    await page.locator("#next-required-step-button-top").click();
  }
  await expect(
    page.getByRole("heading", { name: "Manager's office", exact: true }),
  ).toBeVisible();
}
async function office12(page: Page, mode = "normal") {
  await page.goto(`/e2e/native-offer-review.html?mode=${mode}`);
  expect(
    (await calls(page)).some((m) => String(m.action).startsWith("begin")),
  ).toBe(false);
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await page
    .getByRole("button", { name: "Resume saved weekly accounts", exact: true })
    .click();
  await expect(
    page.getByRole("heading", { name: "Cash-flow report", exact: true }),
  ).toBeVisible();
  await returnOffice(
    page,
    fixture.priorWeekly.accounts.computer_transfers.length,
  );
}
async function offers12(page: Page, mode = "normal") {
  await office12(page, mode);
  await expect(page.locator("#next-required-step-button-top")).toHaveText(
    "REVIEW TRANSFER INBOX →",
  );
  await page.locator("#next-required-step-button-top").click();
  await expect(
    page.getByRole("heading", {
      name: "Weekly transfer inbox · 3 offers",
      exact: true,
    }),
  ).toBeVisible();
  await expect(
    page.getByText("PENDING · NOT REVIEWED", { exact: true }),
  ).toHaveCount(3);
}
async function beginReview(page: Page) {
  await page
    .getByRole("button", {
      name: "Keep offers open & return to office",
      exact: true,
    })
    .click();
}
async function office13(page: Page) {
  await expect(
    page.getByRole("heading", { name: "Manager's office", exact: true }),
  ).toBeVisible();
  await expect(
    page.getByText(
      "Offers kept open · review saved. No offers accepted or rejected.",
      { exact: true },
    ),
  ).toBeVisible();
  await expect(page.locator("#next-required-step-button-top")).toHaveText(
    "CONTINUE · PREPARE NEXT MATCH →",
  );
}
async function fourth(page: Page) {
  await page.locator("#next-required-step-button-top").click();
  await page
    .getByRole("button", { name: "ASSISTANT TEAM ADVICE", exact: true })
    .click();
  await page.locator("#next-required-step-button-top").click();
  await page
    .getByRole("button", { name: "NEXT >> LINE UPS >>", exact: true })
    .click();
  await page.locator(".lineup-start-match").click();
  await expect(page.locator(".retro-stadium").first()).toBeVisible();
  await expect(
    page.getByText("Full time · match result saved.", { exact: true }),
  ).toBeVisible({ timeout: 15000 });
}

test("actual Keep open review13→explicit fourth14 renderer→weekly15 retains new unreviewed offer without invented16", async ({
  page,
}) => {
  await offers12(page);
  await beginReview(page);
  await office13(page);
  expect(
    (await calls(page)).filter((m) => m.action === "beginOfferReview"),
  ).toEqual([
    {
      action: "beginOfferReview",
      accountID: fixture.accountID,
      epoch: 3,
      careerID: 1,
      expected_version: 12,
    },
  ]);
  expect(
    (await calls(page)).filter(
      (m) => m.action === "resumeOfferReviewWithoutSubmission",
    ),
  ).toHaveLength(1);
  await page.getByRole("button", { name: "9 Market", exact: true }).click();
  await page.getByRole("button", { name: "OFFERS", exact: true }).click();
  await expect(
    page.getByText("PENDING · REVIEWED", { exact: true }),
  ).toHaveCount(3);
  await page.getByRole("button", { name: "1 Office", exact: true }).click();
  await fourth(page);
  expect(
    (await calls(page)).filter((m) => m.action === "beginFourthFriendly"),
  ).toEqual([expect.objectContaining({ expected_version: 13 })]);
  expect(
    (await calls(page)).some((m) => m.action === "beginWeeklyAccounts"),
  ).toBe(false);
  await page
    .getByRole("button", { name: "CONTINUE · MANAGER OFFICE →", exact: true })
    .first()
    .click();
  await expect(
    page.getByRole("heading", { name: "Cash-flow report", exact: true }),
  ).toBeVisible();
  await returnOffice(page, fixture.weekly.accounts.computer_transfers.length);
  await expect(page.locator("#next-required-step-button-top")).toHaveText(
    "REVIEW TRANSFER INBOX →",
  );
  await page.locator("#next-required-step-button-top").click();
  await expect(
    page.getByRole("heading", {
      name: "Weekly transfer inbox · 4 offers",
      exact: true,
    }),
  ).toBeVisible();
  await expect(
    page.getByText("PENDING · REVIEWED", { exact: true }),
  ).toHaveCount(3);
  await expect(
    page.getByText("PENDING · NOT REVIEWED", { exact: true }),
  ).toHaveCount(1);
  await expect(
    page.getByRole("button", {
      name: "Keep offers open & return to office",
      exact: true,
    }),
  ).toBeEnabled();
  expect(
    (await calls(page)).filter((m) => m.action === "beginOfferReview"),
  ).toHaveLength(1);
  expect(
    (await calls(page)).filter((m) => m.action === "beginWeeklyAccounts"),
  ).toEqual([expect.objectContaining({ expected_version: 14 })]);
  expect(
    await page.evaluate(
      () =>
        (window as unknown as { __offerStatusOverlaps: string[] })
          .__offerStatusOverlaps,
    ),
  ).toEqual([]);
});
test("unknown review uses explicit Check and Continue, preserving one original operation", async ({
  page,
}) => {
  await offers12(page, "unknown");
  await beginReview(page);
  await page
    .getByRole("button", { name: "Check saved offer review", exact: true })
    .click();
  expect(
    (await calls(page)).some((m) => m.action === "confirmOfferReview"),
  ).toBe(false);
  expect(
    (await calls(page)).some(
      (m) => m.action === "resumeOfferReviewWithoutSubmission",
    ),
  ).toBe(false);
  await page
    .getByRole("button", { name: "Continue saved offer review", exact: true })
    .click();
  await office13(page);
  expect(
    (await calls(page)).filter((m) => m.action === "beginOfferReview"),
  ).toHaveLength(1);
});
for (const mode of ["pending-review", "restore-review"]) {
  test(`${mode}: restored review owns continuation over old financial outcomes with no begin`, async ({
    page,
  }) => {
    await page.goto(
      `/e2e/native-offer-review.html?mode=${mode}#/career/1/dashboard`,
    );
    await page
      .getByRole("button", { name: "Resume saved career", exact: true })
      .click();
    expect(
      (await calls(page)).some((m) =>
        [
          "resumeWeeklyWithoutSubmission",
          "resumeDecisionWithoutSubmission",
        ].includes(String(m.action)),
      ),
    ).toBe(false);
    if (mode === "pending-review") {
      await page
        .getByRole("button", { name: "Check saved offer review", exact: true })
        .click();
      await page
        .getByRole("button", {
          name: "Continue saved offer review",
          exact: true,
        })
        .click();
    } else
      await page
        .getByRole("button", { name: "Resume saved offer review", exact: true })
        .click();
    await office13(page);
    expect(
      (await calls(page)).some((m) => String(m.action).startsWith("begin")),
    ).toBe(false);
  });
}
for (const mode of ["receiptfail", "stale-confirm"]) {
  test(`${mode}: failed observation cannot continue or resubmit review`, async ({
    page,
  }) => {
    await offers12(page, mode);
    await beginReview(page);
    await page
      .getByRole("button", { name: "Check saved offer review", exact: true })
      .click();
    if (mode === "stale-confirm") {
      await expect(
        page.getByRole("button", {
          name: "Continue saved offer review",
          exact: true,
        }),
      ).toBeVisible();
      await page
        .getByRole("button", { name: "Check saved offer review", exact: true })
        .click();
    }
    await expect(
      page.getByRole("button", {
        name: "Continue saved offer review",
        exact: true,
      }),
    ).toHaveCount(0);
    expect(
      (await calls(page)).some((m) => m.action === "confirmOfferReview"),
    ).toBe(false);
    expect(
      (await calls(page)).filter((m) => m.action === "beginOfferReview"),
    ).toHaveLength(1);
  });
}
for (const mode of ["freefail", "versionrace", "read-flags"]) {
  test(`${mode}: acknowledged review failed hydration offers only explicit free Resume`, async ({
    page,
  }) => {
    await offers12(page, mode);
    await beginReview(page);
    await expect(
      page.getByRole("button", {
        name: "Resume saved offer review",
        exact: true,
      }),
    ).toBeVisible();
    await page
      .getByRole("button", { name: "Resume saved offer review", exact: true })
      .click();
    await expect
      .poll(
        async () =>
          (await calls(page)).filter(
            (m) => m.action === "resumeOfferReviewWithoutSubmission",
          ).length,
      )
      .toBe(2);
    expect(
      (await calls(page)).filter((m) => m.action === "beginOfferReview"),
    ).toHaveLength(1);
    await expect(
      page.getByText(
        "Offers kept open · review saved. No offers accepted or rejected.",
        { exact: true },
      ),
    ).toHaveCount(0);
  });
}
for (const mode of ["zero", "oversize", "corrupt-flags"]) {
  test(`${mode}: unsupported inbox stays unavailable without review or fourth dispatch`, async ({
    page,
  }) => {
    await office12(page, mode);
    await page.getByRole("button", { name: "9 Market", exact: true }).click();
    await page.getByRole("button", { name: "OFFERS", exact: true }).click();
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
test("explicit false flags remain unreviewed and use the same strict original review", async ({
  page,
}) => {
  await offers12(page, "false-flags");
  await beginReview(page);
  await office13(page);
  expect(
    (await calls(page)).filter((m) => m.action === "beginOfferReview"),
  ).toHaveLength(1);
});
test("mount/hash/elapsed time in Offers cannot submit a review", async ({
  page,
}) => {
  await page.clock.install();
  await offers12(page);
  await page.clock.runFor(20000);
  expect(
    (await calls(page)).some((m) => String(m.action).startsWith("begin")),
  ).toBe(false);
  await beginReview(page);
  await office13(page);
  expect(
    (await calls(page)).filter((m) => m.action === "beginOfferReview"),
  ).toHaveLength(1);
});
for (const mode of ["late-status-view", "late-status-epoch"]) {
  test(`${mode}: mid-sequence invalidation stops later family calls and review state commit`, async ({
    page,
  }) => {
    await offers12(page, mode);
    await beginReview(page);
    await page.waitForFunction(
      () =>
        (window as unknown as { __offerDeferred?: boolean }).__offerDeferred,
    );
    const before = (await calls(page)).filter(
      (m) => m.action === "careerDecisionStatus",
    ).length;
    await page.evaluate((view) => {
      if (view) window.location.hash = "/career/1/squad";
      (
        window as unknown as { __releaseOfferReply: () => void }
      ).__releaseOfferReply();
    }, mode === "late-status-view");
    await page.waitForFunction(
      () =>
        (window as unknown as { __offerReleased?: boolean }).__offerReleased,
    );
    if (mode === "late-status-epoch")
      await expect(
        page.getByRole("heading", { name: "Game connection", exact: true }),
      ).toBeVisible();
    else {
      await page.evaluate(
        () =>
          new Promise<void>((resolve) =>
            requestAnimationFrame(() => requestAnimationFrame(() => resolve())),
          ),
      );
      await expect(page).toHaveURL(/#\/career\/1\/squad$/);
    }
    expect(
      (await calls(page)).filter((m) => m.action === "careerDecisionStatus"),
    ).toHaveLength(before);
    await expect(
      page.getByText(
        "Offers kept open · review saved. No offers accepted or rejected.",
        { exact: true },
      ),
    ).toHaveCount(0);
  });
}
test("late begin epoch change revokes original click before free resume", async ({
  page,
}) => {
  await offers12(page, "late-begin-epoch");
  await beginReview(page);
  await page.waitForFunction(
    () => (window as unknown as { __offerDeferred?: boolean }).__offerDeferred,
  );
  await page.evaluate(() =>
    (
      window as unknown as { __releaseOfferReply: () => void }
    ).__releaseOfferReply(),
  );
  await expect(
    page.getByRole("heading", { name: "Game connection", exact: true }),
  ).toBeVisible();
  expect(
    (await calls(page)).some(
      (m) => m.action === "resumeOfferReviewWithoutSubmission",
    ),
  ).toBe(false);
});
test("operation-start generation prevents same-career/hash ABA review hydration", async ({
  page,
}) => {
  await offers12(page, "resume-aba");
  await beginReview(page);
  await page.waitForFunction(
    () => (window as unknown as { __offerDeferred?: boolean }).__offerDeferred,
  );
  await page
    .getByRole("button", { name: "ESC Save room", exact: true })
    .click();
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await page.evaluate(() =>
    (
      window as unknown as { __releaseOfferReply: () => void }
    ).__releaseOfferReply(),
  );
  await page.waitForFunction(
    () => (window as unknown as { __offerReleased?: boolean }).__offerReleased,
  );
  await page.evaluate(
    () =>
      new Promise<void>((resolve) =>
        requestAnimationFrame(() => requestAnimationFrame(() => resolve())),
      ),
  );
  await expect(
    page.getByRole("heading", { name: "Manager's office", exact: true }),
  ).toHaveCount(0);
  // The first reopen met an in-flight adapter action; only a fresh explicit tap retries its free status read.
  await expect(
    page.getByText("Wait for the offer review check.", { exact: true }),
  ).toBeVisible();
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await expect(
    page.getByRole("button", {
      name: "Resume saved offer review",
      exact: true,
    }),
  ).toBeEnabled();
  await page
    .getByRole("button", { name: "Resume saved offer review", exact: true })
    .click();
  await office13(page);
  expect(
    (await calls(page)).filter((m) => m.action === "beginOfferReview"),
  ).toHaveLength(1);
});
test("latest weekly15 restore does not resume old review13 and keeps new pending offer", async ({
  page,
}) => {
  await page.goto("/e2e/native-offer-review.html?mode=restore15");
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await page
    .getByRole("button", { name: "Resume saved weekly accounts", exact: true })
    .click();
  await expect(
    page.getByRole("heading", { name: "Cash-flow report", exact: true }),
  ).toBeVisible();
  await returnOffice(page, fixture.weekly.accounts.computer_transfers.length);
  expect(
    (await calls(page)).some(
      (m) => m.action === "resumeOfferReviewWithoutSubmission",
    ),
  ).toBe(false);
  await page.locator("#next-required-step-button-top").click();
  await expect(
    page.getByText("PENDING · NOT REVIEWED", { exact: true }),
  ).toHaveCount(1);
  expect(
    (await calls(page)).some((m) => String(m.action).startsWith("begin")),
  ).toBe(false);
});
test("saved fourth compact recovery remains honest and does not borrow review history", async ({
  page,
}) => {
  await page.goto("/e2e/native-offer-review.html?mode=compact");
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await page
    .getByRole("button", { name: "Check saved match", exact: true })
    .click();
  await page
    .getByRole("button", { name: "View saved result", exact: true })
    .click();
  await expect(
    page.getByRole("region", { name: "Saved match summary", exact: true }),
  ).toContainText("Sparta Prague 3–2 My Club");
  await expect(page.locator(".retro-stadium")).toHaveCount(0);
  expect(
    (await calls(page)).some(
      (m) =>
        m.action === "resumeOfferReviewWithoutSubmission" ||
        String(m.action).startsWith("begin"),
    ),
  ).toBe(false);
});
