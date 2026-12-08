import { expect, test, type Page } from "@playwright/test";
const actions = (page: Page) =>
  page.evaluate(() =>
    (
      window as unknown as {
        __nativeLoadCalls: { action: string; path?: string }[];
      }
    ).__nativeLoadCalls
      .filter(
        (call) =>
          ![
            "status",
            "read",
            "careerWeeklyStatus",
            "careerDecisionStatus",
            "careerMatchStatus",
            "careerOfferReviewStatus",
          ].includes(call.action),
      )
      .map((call) => call.action),
  );

test("mount/hash do not charge; POST-equivalent begin, receipt and acknowledgement each require a distinct tap", async ({
  page,
}) => {
  await page.goto("/e2e/native-load.html#/career/7/dashboard");
  await expect(
    page.getByRole("heading", { name: "Saved careers", exact: true }),
  ).toBeVisible();
  expect(await actions(page)).toEqual(["careerLoadStatus"]);
  await page
    .getByRole("button", { name: "Load career · 1 credit", exact: true })
    .dblclick();
  await expect(
    page.getByRole("button", { name: "Check saved load", exact: true }),
  ).toBeVisible();
  await expect(
    page.getByRole("button", { name: "Continue to career", exact: true }),
  ).toHaveCount(0);
  expect(
    (await actions(page)).filter((action) => action === "beginCareerLoad"),
  ).toHaveLength(1);
  await page
    .getByRole("button", { name: "Check saved load", exact: true })
    .click();
  await expect(
    page.getByRole("button", { name: "Continue to career", exact: true }),
  ).toBeVisible();
  expect(await actions(page)).not.toContain("confirmCareerLoad");
  expect(await actions(page)).not.toContain("resumeCareerWithoutCharge");
  await page
    .getByRole("button", { name: "Continue to career", exact: true })
    .click();
  await expect(
    page.getByText(
      "Career reads unavailable. Resume saved career again for free.",
    ),
  ).toBeVisible();
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  expect(
    (await actions(page)).filter((action) => action === "beginCareerLoad"),
  ).toHaveLength(1);
  expect(
    (await actions(page)).filter((action) => action === "confirmCareerLoad"),
  ).toHaveLength(1);
  expect(
    (await actions(page)).filter(
      (action) => action === "resumeCareerWithoutCharge",
    ),
  ).toHaveLength(2);
});

test("confirmed hash restoration offers explicit free resume and never begins a new load", async ({
  page,
}) => {
  await page.goto("/e2e/native-load.html?confirmed=1#/career/7/dashboard");
  await expect(
    page.getByRole("button", { name: "Resume saved career", exact: true }),
  ).toBeVisible();
  expect(await actions(page)).toEqual(["careerLoadStatus"]);
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await expect(
    page.getByText(
      "Career reads unavailable. Resume saved career again for free.",
    ),
  ).toBeVisible();
  expect(await actions(page)).toEqual([
    "careerLoadStatus",
    "resumeCareerWithoutCharge",
  ]);
});

test("unresolved observation cannot acknowledge and unsupported capability cannot start", async ({
  page,
}) => {
  await page.goto("/e2e/native-load.html?unresolved=1");
  await page
    .getByRole("button", { name: "Load career · 1 credit", exact: true })
    .click();
  await page
    .getByRole("button", { name: "Check saved load", exact: true })
    .click();
  await expect(
    page.getByRole("button", { name: "Continue to career", exact: true }),
  ).toHaveCount(0);
  expect(await actions(page)).not.toContain("confirmCareerLoad");
  await page.goto("/e2e/native-load.html?unsupported=1");
  await expect(
    page.getByText(/save room is temporarily unavailable/i),
  ).toBeVisible();
  await expect(
    page.getByRole("button", { name: "Load career · 1 credit", exact: true }),
  ).toHaveCount(0);
  expect(await actions(page)).toEqual(["careerLoadStatus"]);
});

test("direct successful Load reply sequences one free resume; failed reads require a new free tap", async ({
  page,
}) => {
  await page.goto("/e2e/native-load.html?normal=1");
  await page
    .getByRole("button", { name: "Load career · 1 credit", exact: true })
    .click();
  await expect(
    page.getByText(
      "Career reads unavailable. Resume saved career again for free.",
    ),
  ).toBeVisible();
  expect(await actions(page)).toEqual([
    "careerLoadStatus",
    "beginCareerLoad",
    "resumeCareerWithoutCharge",
  ]);
  await expect(
    page.getByRole("button", { name: "Check saved load", exact: true }),
  ).toHaveCount(0);
  await expect(
    page.getByRole("button", { name: "Continue to career", exact: true }),
  ).toHaveCount(0);
  await page
    .getByRole("button", { name: "Resume saved career", exact: true })
    .click();
  await expect
    .poll(
      async () =>
        (await actions(page)).filter(
          (action) => action === "resumeCareerWithoutCharge",
        ).length,
    )
    .toBe(2);
  expect(
    (await actions(page)).filter((action) => action === "beginCareerLoad"),
  ).toHaveLength(1);
});

test("account epoch changing during successful begin revokes the old click before free resume", async ({
  page,
}) => {
  await page.goto("/e2e/native-load.html?stale-begin=1");
  await page
    .getByRole("button", { name: "Load career · 1 credit", exact: true })
    .click();
  await expect(
    page.getByRole("heading", { name: "Game connection", exact: true }),
  ).toBeVisible();
  expect(await actions(page)).toEqual(["careerLoadStatus", "beginCareerLoad"]);
});
