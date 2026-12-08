import { expect, test, type Page } from "@playwright/test";
const actions = (page: Page) =>
  page.evaluate(() =>
    (
      window as unknown as { __nativeWeeklyCalls: { action: string }[] }
    ).__nativeWeeklyCalls.map((m) => m.action),
  );
async function fullTime(page: Page, mode = "normal") {
  await page.goto(`/e2e/native-weekly.html?mode=${mode}`);
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await page
    .getByRole("button", { name: "Resume saved match", exact: true })
    .click();
  await page.locator(".lineup-start-match").click();
  await expect(
    page.getByText("Full time · match result saved.", { exact: true }),
  ).toBeVisible({ timeout: 15000 });
  expect(await actions(page)).not.toContain("beginWeeklyAccounts");
}
async function continueAccounts(page: Page) {
  await page
    .getByRole("button", { name: "CONTINUE · MANAGER OFFICE →", exact: true })
    .first()
    .click();
}

test("explicit postmatch Continue shows actual ledger once and preserves credit balance", async ({
  page,
}) => {
  await fullTime(page);
  await continueAccounts(page);
  await expect(
    page.getByRole("heading", { name: "Cash-flow report", exact: true }),
  ).toBeVisible();
  await expect(
    page.getByText("Weekly player wages", { exact: true }),
  ).toBeVisible();
  await expect(
    page.getByText("Matchday and commercial income", { exact: true }),
  ).toBeVisible();
  expect(
    (await actions(page)).filter((a) => a === "beginWeeklyAccounts"),
  ).toHaveLength(1);
  expect(
    (await actions(page)).filter((a) => a === "resumeWeeklyWithoutSubmission"),
  ).toHaveLength(1);
  expect(
    (await actions(page)).filter((a) => a === "resumeMatchWithoutSubmission"),
  ).toHaveLength(1);
});

test("unknown weekly settlement requires Check then explicit Continue without resubmission", async ({
  page,
}) => {
  await fullTime(page, "unknown");
  await continueAccounts(page);
  await page
    .getByRole("button", { name: "Check saved weekly accounts", exact: true })
    .click();
  await expect(
    page.getByRole("button", {
      name: "Continue saved weekly accounts",
      exact: true,
    }),
  ).toBeVisible();
  expect(await actions(page)).not.toContain("confirmWeeklyAccounts");
  await page
    .getByRole("button", {
      name: "Continue saved weekly accounts",
      exact: true,
    })
    .click();
  await expect(
    page.getByRole("heading", { name: "Cash-flow report", exact: true }),
  ).toBeVisible();
  expect(
    (await actions(page)).filter((a) => a === "beginWeeklyAccounts"),
  ).toHaveLength(1);
});

test("restored weekly version3 resumes without old match/version2 or another financial begin", async ({
  page,
}) => {
  await page.goto("/e2e/native-weekly.html?mode=restored");
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await page
    .getByRole("button", { name: "Resume saved weekly accounts", exact: true })
    .click();
  await expect(
    page.getByRole("heading", { name: "Cash-flow report", exact: true }),
  ).toBeVisible();
  expect(await actions(page)).not.toContain("resumeMatchWithoutSubmission");
  expect(await actions(page)).not.toContain("resumeCareerWithoutCharge");
  expect(await actions(page)).not.toContain("beginWeeklyAccounts");
});

test("acknowledged free-read failure only permits explicit free weekly resume", async ({
  page,
}) => {
  await fullTime(page, "freefail");
  await continueAccounts(page);
  await expect(
    page.getByText(
      "Free weekly reads unavailable. Resume saved weekly accounts for free.",
      { exact: true },
    ),
  ).toBeVisible();
  expect(
    (await actions(page)).filter((a) => a === "resumeWeeklyWithoutSubmission"),
  ).toHaveLength(1);
  await page
    .getByRole("button", { name: "Resume saved weekly accounts", exact: true })
    .click();
  await expect
    .poll(
      async () =>
        (await actions(page)).filter(
          (a) => a === "resumeWeeklyWithoutSubmission",
        ).length,
    )
    .toBe(2);
  expect(
    (await actions(page)).filter((a) => a === "beginWeeklyAccounts"),
  ).toHaveLength(1);
});

test("weekly version race cannot show a mixed financial report", async ({
  page,
}) => {
  await fullTime(page, "versionrace");
  await continueAccounts(page);
  await expect(
    page.getByText(/Career changed\. Resume saved career again/),
  ).toBeVisible();
  await expect(
    page.getByRole("heading", { name: "Cash-flow report", exact: true }),
  ).toHaveCount(0);
  expect(
    (await actions(page)).filter((a) => a === "beginWeeklyAccounts"),
  ).toHaveLength(1);
});

test("restored due source permits one explicit settlement without restoring old match", async ({
  page,
}) => {
  await page.goto("/e2e/native-weekly.html?mode=due");
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await page
    .getByRole("button", { name: "Process weekly accounts", exact: true })
    .click();
  await expect(
    page.getByRole("heading", { name: "Cash-flow report", exact: true }),
  ).toBeVisible();
  expect(await actions(page)).not.toContain("resumeMatchWithoutSubmission");
  expect(
    (await actions(page)).filter((a) => a === "beginWeeklyAccounts"),
  ).toHaveLength(1);
});

test("restored unknown weekly outcome never auto begins or acknowledges", async ({
  page,
}) => {
  await page.goto("/e2e/native-weekly.html?mode=restored-unknown");
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await expect(
    page.getByRole("button", {
      name: "Check saved weekly accounts",
      exact: true,
    }),
  ).toBeVisible();
  expect(await actions(page)).not.toContain("beginWeeklyAccounts");
  expect(await actions(page)).not.toContain("confirmWeeklyAccounts");
  expect(await actions(page)).not.toContain("resumeMatchWithoutSubmission");
});

test("failed receipt remains unresolved without financial retry or ledger display", async ({
  page,
}) => {
  await fullTime(page, "receiptfail");
  await continueAccounts(page);
  await page
    .getByRole("button", { name: "Check saved weekly accounts", exact: true })
    .click();
  await expect(
    page.getByText(/weekly accounts action could not be verified/),
  ).toBeVisible();
  expect(await actions(page)).not.toContain("confirmWeeklyAccounts");
  expect(await actions(page)).not.toContain("resumeWeeklyWithoutSubmission");
  await expect(
    page.getByRole("heading", { name: "Cash-flow report", exact: true }),
  ).toHaveCount(0);
});

for (const mode of ["epoch", "view"]) {
  test(`${mode} change during settlement revokes the original click before free resume`, async ({
    page,
  }) => {
    await fullTime(page, mode);
    await continueAccounts(page);
    if (mode === "epoch")
      await expect(
        page.getByRole("heading", { name: "Game connection", exact: true }),
      ).toBeVisible();
    else
      await expect(
        page.getByRole("button", {
          name: "Refresh weekly accounts status",
          exact: true,
        }),
      ).toBeVisible();
    expect(
      (await actions(page)).filter((a) => a === "beginWeeklyAccounts"),
    ).toHaveLength(1);
    expect(await actions(page)).not.toContain("resumeWeeklyWithoutSubmission");
  });
}

test("ledger continuation reaches actual pending Club Decisions without accepting any queue", async ({
  page,
}) => {
  await page.goto("/e2e/native-weekly.html?mode=restored");
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await page
    .getByRole("button", { name: "Resume saved weekly accounts", exact: true })
    .click();
  await page
    .getByRole("button", {
      name: "CONTINUE · TRANSFER ROUND-UP →",
      exact: true,
    })
    .first()
    .click();
  await page
    .getByRole("button", { name: "CONTINUE · TRIALIST REVIEW →", exact: true })
    .first()
    .click();
  await expect(
    page.getByText(
      "Contract renewals and academy reviews are ready in Club Decisions.",
      { exact: true },
    ),
  ).toBeVisible();
  expect(
    (await actions(page)).filter((a) =>
      /beginClubDecision|economyCommand|livingCommand/.test(a),
    ),
  ).toEqual([]);
  expect(await actions(page)).not.toContain("resumeMatchWithoutSubmission");
  expect(await actions(page)).not.toContain("beginWeeklyAccounts");
});

test("ledger to Save Room to same-career weekly resume clears the old presentation", async ({
  page,
}) => {
  await page.goto("/e2e/native-weekly.html?mode=restored");
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await page
    .getByRole("button", { name: "Resume saved weekly accounts", exact: true })
    .click();
  await expect(
    page.getByRole("heading", { name: "Cash-flow report", exact: true }),
  ).toBeVisible();
  await page
    .getByRole("button", { name: "ESC Save room", exact: true })
    .click();
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await expect(
    page.getByRole("button", {
      name: "Resume saved weekly accounts",
      exact: true,
    }),
  ).toBeVisible();
  await expect(
    page.getByRole("heading", { name: "Cash-flow report", exact: true }),
  ).toHaveCount(0);
  await page
    .getByRole("button", { name: "Resume saved weekly accounts", exact: true })
    .click();
  await expect(
    page.getByRole("heading", { name: "Cash-flow report", exact: true }),
  ).toBeVisible();
  expect(
    (await actions(page)).filter((a) => a === "resumeWeeklyWithoutSubmission"),
  ).toHaveLength(2);
  expect(await actions(page)).not.toContain("beginWeeklyAccounts");
  expect(await actions(page)).not.toContain("resumeMatchWithoutSubmission");
});
