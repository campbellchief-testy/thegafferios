import { expect, test, type Page } from "@playwright/test";
const calls = (page: Page) =>
  page.evaluate(
    () =>
      (window as unknown as { __nextFriendlyCalls: Record<string, unknown>[] })
        .__nextFriendlyCalls,
  );
async function office7(page: Page, mode = "normal") {
  await page.goto(`/e2e/native-next-friendly.html?mode=${mode}`);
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
async function kickoff2(page: Page) {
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
  await page
    .getByRole("button", { name: "ASSISTANT TEAM ADVICE", exact: true })
    .click();
  await expect(page.locator("#next-required-step-button-top")).toBeEnabled();
  await page.locator("#next-required-step-button-top").click();
  await page
    .getByRole("button", { name: "NEXT >> LINE UPS >>", exact: true })
    .click();
}
async function finish2(page: Page) {
  await page.locator(".lineup-start-match").click();
  await expect(page.locator(".retro-stadium").first()).toBeVisible();
  await expect(
    page.getByText("Full time · match result saved.", { exact: true }),
  ).toBeVisible({ timeout: 15000 });
}

test("actual closure7→away match8 full renderer→weekly9→explicit youth signing10", async ({
  page,
}) => {
  await office7(page);
  await kickoff2(page);
  await expect(page.locator(".lineup-start-match")).toBeVisible();
  expect(
    (await calls(page)).filter((m) => m.action === "beginNextFriendly"),
  ).toHaveLength(1);
  expect(
    (await calls(page)).some((m) => m.action === "beginFirstFriendly"),
  ).toBe(false);
  await finish2(page);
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
  await page
    .getByRole("button", {
      name: /^CONTINUE · TRANSFER ROUND-UP →/,
    })
    .first()
    .click();
  await page
    .getByRole("button", { name: /^CONTINUE · TRIALIST REVIEW →/ })
    .first()
    .click();
  await page
    .getByRole("button", {
      name: "View Jack McKreth trialist details",
      exact: true,
    })
    .click();
  await page
    .getByRole("button", { name: "SIGN AS YOUTH", exact: true })
    .click();
  await expect(
    page.getByRole("heading", { name: "Manager's office", exact: true }),
  ).toBeVisible();
  const actual = await calls(page),
    match = actual.find((m) => m.action === "beginNextFriendly")!;
  expect(match.expected_version).toBe(7);
  expect(
    ["fixture_index", "operation_id", "intent_sha256"].some(
      (key) => key in match,
    ),
  ).toBe(false);
  expect(
    actual
      .filter((m) => m.action === "beginWeeklyAccounts")
      .map((m) => m.expected_version),
  ).toEqual([8]);
  expect(
    actual
      .filter((m) => m.action === "beginClubDecision")
      .map((m) => [m.expected_version, m.decisionAction]),
  ).toEqual([[9, "sign-trialist"]]);
});

test("pending next match outranks historical confirmed Decision7 and weekly4", async ({
  page,
}) => {
  await page.goto(
    "/e2e/native-next-friendly.html?mode=pending-next#/career/1/dashboard",
  );
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await expect(page.locator("#next-required-step-button-top")).toHaveText(
    "CHECK SAVED MATCH →",
  );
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
  await expect(page.locator(".lineup-start-match")).toBeVisible();
  expect(
    (await calls(page)).some((m) => String(m.action).startsWith("begin")),
  ).toBe(false);
});

test("lost full response uses actual compact second summary without fake replay", async ({
  page,
}) => {
  await page.goto("/e2e/native-next-friendly.html?mode=compact");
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
  ).toContainText("Anderlecht 0–2 My Club");
  await expect(page.locator(".retro-stadium")).toHaveCount(0);
  await page
    .getByRole("button", { name: "ESC Save room", exact: true })
    .click();
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await expect(
    page.getByRole("button", { name: "Process weekly accounts", exact: true }),
  ).toBeVisible();
  await expect(
    page.getByRole("region", { name: "Saved match summary", exact: true }),
  ).toHaveCount(0);
});

for (const mode of ["youth-expired", "stale-news"]) {
  test(`${mode} display does not create a senior required-queue blocker`, async ({
    page,
  }) => {
    await office7(page, mode);
    await expect(page.locator("#next-required-step-button-top")).toHaveText(
      "CONTINUE · PREPARE NEXT MATCH →",
    );
    await kickoff2(page);
    await expect(page.locator(".lineup-start-match")).toBeVisible();
    expect(
      (await calls(page)).filter((m) => m.action === "beginNextFriendly"),
    ).toHaveLength(1);
  });
}

test("genuine raw expired count mismatch remains blocking", async ({
  page,
}) => {
  await page.goto("/e2e/native-next-friendly.html?mode=queue-mismatch");
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await page
    .getByRole("button", { name: "Resume saved decision", exact: true })
    .click();
  await expect(
    page.getByText(
      "Saved decision queues changed. Resume saved decision again for free.",
      { exact: true },
    ),
  ).toBeVisible();
  await expect(
    page.getByRole("heading", { name: "Manager's office", exact: true }),
  ).toHaveCount(0);
  expect(
    (await calls(page)).some((m) => m.action === "beginNextFriendly"),
  ).toBe(false);
});

test("mixed -3/round1 direct team kickoff never calls beginNext", async ({
  page,
}) => {
  await office7(page, "mixed-pair");
  await page.getByRole("button", { name: "3 Pick team", exact: true }).click();
  await page
    .getByRole("button", { name: "ASSISTANT TEAM ADVICE", exact: true })
    .click();
  await page.getByRole("button", { name: "PLAY MATCH", exact: true }).click();
  await page
    .getByRole("button", { name: "NEXT → MATCH PREVIEW", exact: true })
    .click();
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

for (const mode of ["unknown", "receiptfail"]) {
  test(`${mode} next intent never borrows a historical confirmation or retries`, async ({
    page,
  }) => {
    await office7(page, mode);
    await kickoff2(page);
    await page
      .getByRole("button", { name: "Check saved match", exact: true })
      .click();
    if (mode === "unknown") {
      await expect(
        page.getByRole("button", { name: "View saved result", exact: true }),
      ).toBeVisible();
      expect(
        (await calls(page)).some((m) => m.action === "confirmMatchReceipt"),
      ).toBe(false);
      await page
        .getByRole("button", { name: "View saved result", exact: true })
        .click();
      await expect(page.locator(".lineup-start-match")).toBeVisible();
    } else
      await expect(
        page.getByRole("button", { name: "View saved result", exact: true }),
      ).toHaveCount(0);
    expect(
      (await calls(page)).filter((m) => m.action === "beginNextFriendly"),
    ).toHaveLength(1);
  });
}

test("acknowledged second free-read failure only retries free resume", async ({
  page,
}) => {
  await office7(page, "freefail");
  await kickoff2(page);
  await expect(
    page.getByText(
      "Free next-friendly reads unavailable. Resume saved match for free.",
      { exact: true },
    ),
  ).toBeVisible();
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
    (await calls(page)).filter((m) => m.action === "beginNextFriendly"),
  ).toHaveLength(1);
});

test("deferred status after hash navigation cannot install a new weekly stage", async ({
  page,
}) => {
  await office7(page, "late-status-view");
  await kickoff2(page);
  await page.waitForFunction(
    () =>
      (window as unknown as { __nextStatusDeferred?: boolean })
        .__nextStatusDeferred,
  );
  const matchReadsBeforeRelease = (await calls(page)).filter((m) => m.action === "careerMatchStatus").length;
  await page.evaluate(() => {
    window.location.hash = "/career/1/squad";
    (
      window as unknown as { __releaseNextStatus: () => void }
    ).__releaseNextStatus();
  });
  await page.waitForFunction(
    () =>
      (window as unknown as { __nextStatusReleased?: boolean })
        .__nextStatusReleased,
  );
  await page.evaluate(
    () =>
      new Promise<void>((resolve) =>
        requestAnimationFrame(() => requestAnimationFrame(() => resolve())),
      ),
  );
  await expect(page).toHaveURL(/#\/career\/1\/squad$/);
  expect((await calls(page)).filter((m) => m.action === "careerMatchStatus")).toHaveLength(matchReadsBeforeRelease);
  await expect(
    page.getByRole("button", { name: "Process weekly accounts", exact: true }),
  ).toHaveCount(0);
  await expect(page.locator(".lineup-start-match")).toHaveCount(0);
});

test("deferred status after epoch change clears private game UI", async ({
  page,
}) => {
  await office7(page, "late-status-epoch");
  await kickoff2(page);
  await page.waitForFunction(
    () =>
      (window as unknown as { __nextStatusDeferred?: boolean })
        .__nextStatusDeferred,
  );
  const matchReadsBeforeRelease = (await calls(page)).filter((m) => m.action === "careerMatchStatus").length;
  await page.evaluate(() =>
    (
      window as unknown as { __releaseNextStatus: () => void }
    ).__releaseNextStatus(),
  );
  await expect(
    page.getByRole("heading", { name: "Game connection", exact: true }),
  ).toBeVisible();
  expect(
    (await calls(page)).some((m) => m.action === "beginWeeklyAccounts"),
  ).toBe(false);
  expect((await calls(page)).filter((m) => m.action === "careerMatchStatus")).toHaveLength(matchReadsBeforeRelease);
});

test("outer deferred resume cannot survive same-career same-hash reopen ABA", async ({
  page,
}) => {
  await office7(page, "resume-aba");
  await page
    .getByRole("button", { name: "ESC Save room", exact: true })
    .click();
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await page
    .getByRole("button", { name: "Resume saved decision", exact: true })
    .click();
  await page.waitForFunction(
    () =>
      (window as unknown as { __nextResumeDeferred?: boolean })
        .__nextResumeDeferred,
  );
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await page.evaluate(() =>
    (
      window as unknown as { __releaseNextResume: () => void }
    ).__releaseNextResume(),
  );
  await page.waitForFunction(
    () =>
      (window as unknown as { __nextResumeReleased?: boolean })
        .__nextResumeReleased,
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
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await page
    .getByRole("button", { name: "Resume saved decision", exact: true })
    .click();
  await expect(
    page.getByRole("heading", { name: "Manager's office", exact: true }),
  ).toBeVisible();
  expect(
    (await calls(page)).some((m) => String(m.action).startsWith("begin")),
  ).toBe(false);
});

test("elapsed postmatch clock cannot submit weekly until explicit Continue", async ({
  page,
}) => {
  await page.clock.install();
  await office7(page);
  await kickoff2(page);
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
    page.locator("#next-required-step-button-top"),
  ).not.toContainText("AUTO");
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


test("shared native status admission serializes recovery reads without overlap or new submission", async ({ page }) => {
  await office7(page, "shared-status-admission");
  expect(await page.evaluate(() => (window as unknown as { __statusOverlaps: string[] }).__statusOverlaps)).toEqual([]);
  const messages = await calls(page);
  expect(messages.filter((m) => ["careerDecisionStatus", "careerWeeklyStatus", "careerMatchStatus"].includes(String(m.action))).map((m) => m.action)).toEqual([
    "careerDecisionStatus", "careerWeeklyStatus", "careerMatchStatus",
    "careerDecisionStatus", "careerWeeklyStatus", "careerMatchStatus",
  ]);
  expect(messages.filter((m) => String(m.action).startsWith("begin") || String(m.action).startsWith("confirm"))).toEqual([]);
  expect(messages.filter((m) => m.action === "resumeDecisionWithoutSubmission")).toHaveLength(1);
});
