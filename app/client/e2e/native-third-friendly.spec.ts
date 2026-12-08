import { expect, test, type Page } from "@playwright/test";
const calls = (page: Page) =>
  page.evaluate(
    () =>
      (window as unknown as { __thirdFriendlyCalls: Record<string, unknown>[] })
        .__thirdFriendlyCalls,
  );
async function office10(page: Page, mode = "normal") {
  await page.goto(`/e2e/native-third-friendly.html?mode=${mode}`);
  expect(
    (await calls(page)).some((m) => String(m.action).startsWith("begin")),
  ).toBe(false);
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await page
    .getByRole("button", { name: "Resume saved decision", exact: true })
    .click();
  await expect(
    page.getByRole("heading", { name: "Manager's office", exact: true }),
  ).toBeVisible();
}
async function preview3(page: Page) {
  await expect(page.locator("#next-required-step-button-top")).toHaveText(
    "CONTINUE · PREPARE NEXT MATCH →",
  );
  await page.locator("#next-required-step-button-top").click();
  await page
    .getByRole("button", { name: "ASSISTANT TEAM ADVICE", exact: true })
    .click();
  await page.locator("#next-required-step-button-top").click();
  await page
    .getByRole("button", { name: "NEXT >> LINE UPS >>", exact: true })
    .click();
}
async function recoverCompact(page: Page, mode: string) {
  await page.goto(`/e2e/native-third-friendly.html?mode=${mode}`);
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await expect(
    page.getByRole("button", { name: "Check saved match", exact: true }),
  ).toBeVisible();
  expect(
    (await calls(page)).some((m) =>
      [
        "resumeDecisionWithoutSubmission",
        "resumeWeeklyWithoutSubmission",
      ].includes(String(m.action)),
    ),
  ).toBe(false);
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
  ).toContainText("My Club 2–1 Q.P.R");
  await expect(page.locator(".retro-stadium")).toHaveCount(0);
  expect(
    (await calls(page)).some((m) => String(m.action).startsWith("begin")),
  ).toBe(false);
}

test("actual release10→explicit home third11 renderer→weekly12 ledger→saved Office without invented decisions", async ({
  page,
}) => {
  await office10(page);
  await preview3(page);
  await expect(page.locator(".lineup-start-match")).toBeVisible();
  const begin = (await calls(page)).filter(
    (m) => m.action === "beginThirdFriendly",
  );
  expect(begin).toHaveLength(1);
  expect(begin[0].expected_version).toBe(10);
  for (const key of [
    "fixture_index",
    "operation_id",
    "source_match_operation_id",
    "weekly_operation_id",
    "url",
  ])
    expect(begin[0]).not.toHaveProperty(key);
  expect(
    (await calls(page)).some((m) =>
      ["beginFirstFriendly", "beginNextFriendly"].includes(String(m.action)),
    ),
  ).toBe(false);
  await page.locator(".lineup-start-match").click();
  await expect(page.locator(".retro-stadium").first()).toBeVisible();
  await expect(
    page.getByText("Full time · match result saved.", { exact: true }),
  ).toBeVisible({ timeout: 15000 });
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
  await expect(
    page.getByText("Weekly player wages", { exact: true }),
  ).toBeVisible();
  await expect(
    page.getByText("Premier League television distribution", { exact: true }),
  ).toBeVisible();
  expect(
    (await calls(page)).filter((m) => m.action === "beginWeeklyAccounts"),
  ).toEqual([expect.objectContaining({ expected_version: 11 })]);
  await expect(page.locator("#next-required-step-button-top")).toHaveText(
    /^CONTINUE · TRANSFER ROUND-UP →/,
  );
  await page.locator("#next-required-step-button-top").click();
  await expect(
    page.getByRole("heading", {
      name: "Moves around the leagues",
      exact: true,
    }),
  ).toBeVisible();
  await expect(page.getByText("Nicos Charitou", { exact: true })).toBeVisible();
  await page.locator("#next-required-step-button-top").click();
  await expect(
    page.getByRole("heading", { name: "Manager's office", exact: true }),
  ).toBeVisible();
  expect(
    (await calls(page)).some((m) => m.action === "beginClubDecision"),
  ).toBe(false);
  await page
    .getByRole("button", { name: "ESC Save room", exact: true })
    .click();
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await page
    .getByRole("button", { name: "Resume saved weekly accounts", exact: true })
    .click();
  await expect(
    page.getByRole("heading", { name: "Cash-flow report", exact: true }),
  ).toBeVisible();
  expect(
    (await calls(page)).filter(
      (m) => m.action === "resumeMatchWithoutSubmission",
    ),
  ).toHaveLength(1);
  expect(
    (await calls(page)).filter((m) => m.action === "beginWeeklyAccounts"),
  ).toHaveLength(1);
  expect(
    await page.evaluate(
      () =>
        (window as unknown as { __thirdStatusOverlaps: string[] })
          .__thirdStatusOverlaps,
    ),
  ).toEqual([]);
});
for (const mode of ["compact", "pending-third"]) {
  test(`${mode}: actual compact third restart outranks older financial history with no dispatch`, async ({
    page,
  }) => {
    await recoverCompact(page, mode);
    await page
      .getByRole("button", { name: "ESC Save room", exact: true })
      .click();
    await page
      .getByRole("button", { name: "Resume saved career", exact: true })
      .click();
    await expect(
      page.getByRole("button", {
        name: "Process weekly accounts",
        exact: true,
      }),
    ).toBeVisible();
    await expect(
      page.getByRole("region", { name: "Saved match summary", exact: true }),
    ).toHaveCount(0);
  });
}
for (const mode of ["unknown", "receiptfail"]) {
  test(`${mode}: third begin cannot borrow historical confirmation or retry`, async ({
    page,
  }) => {
    await office10(page, mode);
    await preview3(page);
    await expect(
      page.getByRole("button", { name: "Check saved match", exact: true }),
    ).toBeVisible();
    expect(
      (await calls(page)).filter((m) => m.action === "beginThirdFriendly"),
    ).toHaveLength(1);
    expect(
      (await calls(page)).some(
        (m) => m.action === "resumeMatchWithoutSubmission",
      ),
    ).toBe(false);
    await page
      .getByRole("button", { name: "Check saved match", exact: true })
      .click();
    if (mode === "unknown") {
      await page
        .getByRole("button", { name: "View saved result", exact: true })
        .click();
      await expect(page.locator(".lineup-start-match")).toBeVisible();
    } else {
      await expect(
        page.getByRole("button", { name: "View saved result", exact: true }),
      ).toHaveCount(0);
    }
    expect(
      (await calls(page)).filter((m) => m.action === "beginThirdFriendly"),
    ).toHaveLength(1);
  });
}
for (const mode of ["freefail", "versionrace"]) {
  test(`${mode}: third free-read failure offers only explicit free Resume`, async ({
    page,
  }) => {
    await office10(page, mode);
    await preview3(page);
    await expect(
      page.getByRole("button", { name: "Resume saved match", exact: true }),
    ).toBeVisible();
    await expect(page.locator(".lineup-start-match")).toHaveCount(0);
    await page
      .getByRole("button", { name: "Resume saved match", exact: true })
      .click();
    await expect
      .poll(
        async () =>
          (await calls(page)).filter(
            (m) => m.action === "resumeMatchWithoutSubmission",
          ).length,
      )
      .toBe(2);
    expect(
      (await calls(page)).filter((m) => m.action === "beginThirdFriendly"),
    ).toHaveLength(1);
  });
}
test("epoch change after third begin cannot hydrate the old click", async ({
  page,
}) => {
  await office10(page, "epoch");
  await preview3(page);
  await expect(
    page.getByRole("heading", { name: "Game connection", exact: true }),
  ).toBeVisible();
  expect(
    (await calls(page)).some(
      (m) => m.action === "resumeMatchWithoutSubmission",
    ),
  ).toBe(false);
});
test("mixed -2/round2 direct PLAY MATCH rejects before beginThird", async ({
  page,
}) => {
  await office10(page, "mixed-pair");
  await page.getByRole("button", { name: "3 Pick team", exact: true }).click();
  await page
    .getByRole("button", { name: "ASSISTANT TEAM ADVICE", exact: true })
    .click();
  await page.getByRole("button", { name: "PLAY MATCH", exact: true }).click();
  await page
    .getByRole("button", { name: "NEXT >> LINE UPS >>", exact: true })
    .click();
  await expect(
    page.getByText(/Only the first three friendlies are available/),
  ).toBeVisible();
  expect(
    (await calls(page)).some((m) => String(m.action).startsWith("begin")),
  ).toBe(false);
});
test("third full-time countdown cannot submit weekly12 without explicit Continue", async ({
  page,
}) => {
  await page.clock.install();
  await office10(page);
  await preview3(page);
  await page.locator(".lineup-start-match").click();
  await page.clock.runFor(6000);
  await expect(
    page.getByText("Full time · match result saved.", { exact: true }),
  ).toBeVisible();
  await page.clock.runFor(16000);
  expect(
    (await calls(page)).some((m) => m.action === "beginWeeklyAccounts"),
  ).toBe(false);
  await expect(
    page.getByRole("button", { name: /CONTINUE · MANAGER OFFICE →.*AUTO/ }),
  ).toHaveCount(0);
  await page
    .getByRole("button", { name: "CONTINUE · MANAGER OFFICE →", exact: true })
    .first()
    .click();
  await expect(
    page.getByRole("heading", { name: "Cash-flow report", exact: true }),
  ).toBeVisible();
  expect(
    (await calls(page)).filter((m) => m.action === "beginWeeklyAccounts"),
  ).toHaveLength(1);
});
