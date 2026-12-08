import { expect, test, type Page } from "@playwright/test";
const calls = (page: Page) =>
  page.evaluate(
    () =>
      (
        window as unknown as {
          __nativeDecisionCalls: Record<string, unknown>[];
        }
      ).__nativeDecisionCalls,
  );
async function decisions(page: Page, mode = "normal") {
  await page.goto(`/e2e/native-decision.html?mode=${mode}`);
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await page
    .getByRole("button", { name: "Resume saved weekly accounts", exact: true })
    .click();
  await expect(
    page.getByRole("heading", { name: "Cash-flow report", exact: true }),
  ).toBeVisible();
  const transfers = page.getByRole("button", {
    name: "CONTINUE · TRANSFER ROUND-UP →",
    exact: true,
  });
  if (await transfers.count()) await transfers.first().click();
  await page
    .getByRole("button", { name: "CONTINUE · TRIALIST REVIEW →", exact: true })
    .first()
    .click();
  await expect(
    page.getByRole("region", { name: "Club decisions", exact: true }),
  ).toBeVisible();
}
async function lowOffer(page: Page) {
  await page.getByRole("button", { name: "RENEW NOW", exact: true }).click();
  await page
    .getByRole("slider", { name: "Weekly wage", exact: true })
    .fill("50000");
  await page
    .getByRole("button", { name: "MAKE CONTRACT OFFER", exact: true })
    .click();
}

test("actual rejected then agreed renewal and explicit academy retain reach saved Office7", async ({
  page,
}) => {
  await decisions(page);
  await lowOffer(page);
  await expect(page.locator(".contract-outcome.rejected")).toHaveText(
    "The player rejected the offer and has increased their demands.",
  );
  expect(
    (await calls(page)).filter((m) => m.action === "beginClubDecision"),
  ).toHaveLength(1);
  await page
    .getByRole("dialog")
    .getByRole("button", { name: "CLOSE ×", exact: true })
    .click();
  await page.getByRole("button", { name: "RENEW NOW", exact: true }).click();
  await expect(page.getByText(/SIGNING-ON FEE/)).toBeVisible();
  await page
    .getByRole("button", { name: "MAKE CONTRACT OFFER", exact: true })
    .click();
  await expect(
    page.getByRole("button", { name: "RENEW NOW", exact: true }),
  ).toHaveCount(0);
  await page
    .getByRole("button", {
      name: "View Jack McKreth trialist details",
      exact: true,
    })
    .click();
  await page
    .getByRole("button", { name: "CONTINUE TRIAL", exact: true })
    .click();
  await expect(
    page.getByRole("heading", { name: "Manager's office", exact: true }),
  ).toBeVisible();
  const actual = await calls(page);
  const begin = actual.filter((m) => m.action === "beginClubDecision");
  expect(begin.map((m) => [m.expected_version, m.decisionAction])).toEqual([
    [4, "renew"],
    [5, "renew"],
    [6, "retain-trialist"],
  ]);
  expect(
    actual.filter((m) => m.action === "resumeDecisionWithoutSubmission"),
  ).toHaveLength(3);
  expect(
    actual.filter((m) => m.action === "resumeWeeklyWithoutSubmission"),
  ).toHaveLength(1);
  expect(actual.some((m) => m.action === "resumeMatchWithoutSubmission")).toBe(
    false,
  );
  expect(
    begin.every(
      (m) =>
        ![
          "operation_id",
          "source_match_operation_id",
          "weekly_operation_id",
        ].some((k) => k in m),
    ),
  ).toBe(true);
});

test("unknown Decision needs explicit Check and Continue and never retries offer", async ({
  page,
}) => {
  await decisions(page, "unknown");
  await lowOffer(page);
  await page
    .getByRole("dialog")
    .getByRole("button", { name: "CLOSE ×", exact: true })
    .click();
  await page
    .getByRole("button", { name: "Check saved decision", exact: true })
    .click();
  await expect(
    page.getByRole("button", { name: "Continue saved decision", exact: true }),
  ).toBeVisible();
  expect(
    (await calls(page)).some((m) => m.action === "confirmClubDecision"),
  ).toBe(false);
  await page
    .getByRole("button", { name: "Continue saved decision", exact: true })
    .click();
  await expect(
    page.getByRole("region", {
      name: "Saved Club Decision outcome",
      exact: true,
    }),
  ).toContainText("The player rejected the offer");
  expect(
    (await calls(page)).filter((m) => m.action === "beginClubDecision"),
  ).toHaveLength(1);
});

for (const mode of ["restored5", "restored7"]) {
  test(`${mode} resumes latest decision without older weekly4/match3`, async ({
    page,
  }) => {
    await page.goto(`/e2e/native-decision.html?mode=${mode}`);
    await page
      .getByRole("button", { name: "Resume saved career", exact: true })
      .click();
    await page
      .getByRole("button", { name: "Resume saved decision", exact: true })
      .click();
    if (mode === "restored7") {
      await expect(
        page.getByRole("heading", { name: "Manager's office", exact: true }),
      ).toBeVisible();
      await expect(page.locator("#next-required-step-button-top")).toHaveText(
        "TRANSFER INBOX REVIEW UNAVAILABLE",
      );
      await expect(
        page.locator("#next-required-step-button-top"),
      ).toBeDisabled();
    } else
      await expect(
        page.getByRole("region", { name: "Club decisions", exact: true }),
      ).toBeVisible();
    expect(
      (await calls(page)).some((m) =>
        [
          "beginClubDecision",
          "resumeWeeklyWithoutSubmission",
          "resumeMatchWithoutSubmission",
          "resumeCareerWithoutCharge",
        ].includes(String(m.action)),
      ),
    ).toBe(false);
  });
}

test("acknowledged Decision read failure offers only free Resume", async ({
  page,
}) => {
  await decisions(page, "freefail");
  await lowOffer(page);
  await page
    .getByRole("dialog")
    .getByRole("button", { name: "CLOSE ×", exact: true })
    .click();
  await expect(
    page.getByText(
      "Free decision reads unavailable. Resume saved decision for free.",
      { exact: true },
    ),
  ).toBeVisible();
  expect(
    (await calls(page)).filter(
      (m) => m.action === "resumeDecisionWithoutSubmission",
    ),
  ).toHaveLength(1);
  await page
    .getByRole("button", { name: "Resume saved decision", exact: true })
    .click();
  await expect
    .poll(
      async () =>
        (await calls(page)).filter(
          (m) => m.action === "resumeDecisionWithoutSubmission",
        ).length,
    )
    .toBe(2);
  expect(
    (await calls(page)).filter((m) => m.action === "beginClubDecision"),
  ).toHaveLength(1);
});

test("Decision version conflict cannot commit mixed queue state", async ({
  page,
}) => {
  await decisions(page, "versionrace");
  await lowOffer(page);
  await page
    .getByRole("dialog")
    .getByRole("button", { name: "CLOSE ×", exact: true })
    .click();
  await expect(
    page.getByText(/Career changed\. Resume saved career again/),
  ).toBeVisible();
  await expect(
    page.getByRole("region", {
      name: "Saved Club Decision outcome",
      exact: true,
    }),
  ).toHaveCount(0);
  expect(
    (await calls(page)).filter((m) => m.action === "beginClubDecision"),
  ).toHaveLength(1);
});

test("failed latest Decision receipt cannot acknowledge or show a saved outcome", async ({
  page,
}) => {
  await decisions(page, "receiptfail");
  await lowOffer(page);
  await page
    .getByRole("dialog")
    .getByRole("button", { name: "CLOSE ×", exact: true })
    .click();
  await page
    .getByRole("button", { name: "Check saved decision", exact: true })
    .click();
  await expect(
    page.getByText(/club decision action could not be verified/),
  ).toBeVisible();
  expect(
    (await calls(page)).some((m) => m.action === "confirmClubDecision"),
  ).toBe(false);
  expect(
    (await calls(page)).some(
      (m) => m.action === "resumeDecisionWithoutSubmission",
    ),
  ).toBe(false);
});

for (const mode of ["epoch", "view"]) {
  test(`${mode} change during explicit Decision blocks old click continuation`, async ({
    page,
  }) => {
    await decisions(page, mode);
    await lowOffer(page);
    if (mode === "epoch")
      await expect(
        page.getByRole("heading", { name: "Game connection", exact: true }),
      ).toBeVisible();
    else {
      const dialog = page.getByRole("dialog");
      if (await dialog.count())
        await dialog
          .getByRole("button", { name: "CLOSE ×", exact: true })
          .click();
      await expect(
        page.getByRole("button", {
          name: "Refresh decision status",
          exact: true,
        }),
      ).toBeVisible();
    }
    expect(
      (await calls(page)).filter((m) => m.action === "beginClubDecision"),
    ).toHaveLength(1);
    expect(
      (await calls(page)).some(
        (m) => m.action === "resumeDecisionWithoutSubmission",
      ),
    ).toBe(false);
  });
}

test("saved Decision ledger to Save Room reopens explicit latest Decision recovery", async ({
  page,
}) => {
  await page.goto("/e2e/native-decision.html?mode=restored7");
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await page
    .getByRole("button", { name: "Resume saved decision", exact: true })
    .click();
  await page
    .getByRole("button", { name: "ESC Save room", exact: true })
    .click();
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await expect(
    page.getByRole("button", { name: "Resume saved decision", exact: true }),
  ).toBeVisible();
  expect(
    (await calls(page)).some((m) =>
      [
        "resumeWeeklyWithoutSubmission",
        "resumeMatchWithoutSubmission",
        "beginClubDecision",
      ].includes(String(m.action)),
    ),
  ).toBe(false);
});
