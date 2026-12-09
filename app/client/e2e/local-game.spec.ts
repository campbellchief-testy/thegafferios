import { expect, test, type Page } from "@playwright/test";
import { existsSync, readFileSync } from "node:fs";
import { createHash } from "node:crypto";
const fixtureURL = new URL(
  "./fixtures/local-controller012-public.json",
  import.meta.url,
);
const provenanceURL = new URL(
  "./fixtures/local-controller012-public.provenance.json",
  import.meta.url,
);
type Stage = {
  id: string;
  reply: { kind: string; value: Record<string, any> };
};
let stages: Stage[];
let semanticRequests: Record<string, Record<string, any>>;
const control = (page: Page) =>
  page.evaluate(
    () =>
      (
        window as unknown as {
          __localCapture: {
            calls: Record<string, unknown>[];
            stages: string[];
            unexpectedFetches: string[];
            error?: string;
          };
        }
      ).__localCapture,
  );
const sha = (bytes: Buffer) => createHash("sha256").update(bytes).digest("hex");
test.beforeAll(() => {
  if (!existsSync(fixtureURL) || !existsSync(provenanceURL))
    throw new Error(
      "Audited actual native fixture/provenance required; absent capture is an open gate, not passing browser coverage.",
    );
  const bytes = readFileSync(fixtureURL),
    provenance = JSON.parse(readFileSync(provenanceURL, "utf8"));
  expect(sha(bytes)).toBe(provenance.fixture_sha256);
  const index = JSON.parse(bytes.toString());
  if (index.format !== "native-r4-capture-index") throw new Error("Actual R4 part index required");
  stages = index.parts.flatMap((part: { file: string; sha256: string; stage_ids: string[] }) => {
    if (!/^local-controller012-public-(round[1-4]|pending-next)\.json$/.test(part.file)) throw new Error("Unapproved fixture part");
    const raw = readFileSync(new URL(`./fixtures/${part.file}`, import.meta.url));
    expect(sha(raw)).toBe(part.sha256);
    const cases: Stage[] = JSON.parse(raw.toString()).cases;
    expect(cases.map((item) => item.id)).toEqual(part.stage_ids);
    return cases;
  });
  expect(new Set(stages.map((item) => item.id)).size).toBe(stages.length);
  semanticRequests = index.semantic_requests;
});
async function openSaved(page: Page, extra = "") {
  const library = stages.find(
    (item) =>
      item.reply.kind === "library" &&
      item.reply.value.currentCareerID &&
      item.reply.value.accountRevision ===
        stages.find((item) => item.id === "created-career")?.reply.value
          .accountRevision,
  );
  test.skip(
    !library,
    "Actual same-context current Library after create was not captured. No fabricated Library.",
  );
  await page.goto(
    `/e2e/local-game.html?libraryStage=${encodeURIComponent(library!.id)}${extra}`,
  );
  await expect(
    page.getByRole("button", { name: "Resume current career for free" }),
  ).toBeVisible();
  expect((await control(page)).error).toBeUndefined();
}
async function completeActualChoices(page: Page, acknowledgementID: string, prefix: string) {
  const weeklyID = acknowledgementID.replace("ack-required-choices", "accounts-presentation");
  const weekly = stages.find((stage) => stage.id === weeklyID)!.reply.value.weekly;
  if (weekly.computer_transfers.length > 0) {
    await expect(page.getByRole("heading", { name: "Moves around the leagues", exact: true })).toBeVisible();
    const before = (await control(page)).calls;
    await page.locator("#next-required-step-button-top").click();
    expect((await control(page)).calls).toEqual(before);
  }
  let previous = stages.find(
    (stage) => stage.id === acknowledgementID,
  )!.reply.value;
  for (const item of stages.filter((stage) =>
    stage.id.startsWith(prefix),
  )) {
    const request = semanticRequests[item.id];
    expect(
      request,
      "Each choice must have a transparent source-pinned native mapping",
    ).toBeDefined();
    if (request.action === "releaseLocalTrialist" || request.action === "retainLocalTrialist") {
      const trialist = previous.living.youth.trialists.find(
        (player: Record<string, unknown>) =>
          player.trialist_key === request.trialistKey,
      );
      await page
        .getByRole("button", {
          name: `View ${trialist.name} trialist details`,
          exact: true,
        })
        .click();
      await page
        .getByRole("dialog")
        .getByRole("button", { name: request.action === "retainLocalTrialist" ? "CONTINUE TRIAL" : "RELEASE", exact: true })
        .click();
    } else if (request.action === "releaseLocalExpiredPlayer") {
      const player = previous.economy.squad_contracts.find(
        (player: Record<string, unknown>) =>
          player.selection_key === request.selectionKey,
      );
      await page
        .getByRole("row")
        .filter({ hasText: player.name })
        .getByRole("button", { name: "RELEASE", exact: true })
        .click();
      await page
        .getByRole("dialog")
        .getByRole("button", { name: "CONFIRM RELEASE", exact: true })
        .click();
    } else if (request.action === "keepLocalOffersOpen") {
      await page.locator("#next-required-step-button-top").click();
      await page
        .getByRole("button", {
          name: "Keep offers open & return to office",
          exact: true,
        })
        .click();
    } else throw new Error("Unobserved choice mapping; no invented decision");
    await expect
      .poll(async () => (await control(page)).stages.includes(item.id))
      .toBe(true);
    previous = item.reply.value;
  }
  expect(previous.continuation).toBe("office");
  await expect(
    page.getByRole("heading", { name: "Manager's office", exact: true }),
  ).toBeVisible();
  expect(
    (await control(page)).calls.filter(
      (call) => call.action === "acknowledgeLocalWeekly",
    ),
  ).toHaveLength(1);
  expect((await control(page)).unexpectedFetches).toEqual([]);
}
test("actual empty Library exposes source setup and no fabricated saves or health", async ({
  page,
}) => {
  await page.goto("/e2e/local-game.html?libraryStage=empty-library-and-setup");
  await expect(
    page.getByRole("heading", { name: "New career", exact: true }),
  ).toBeVisible();
  expect((await control(page)).calls).toEqual([{ action: "localLibrary" }]);
  await expect(page.getByText(/verified|recovered|0\s*\/\s*5/i)).toHaveCount(0);
});
test("actual current Library labels projected clock and free Resume does not Load", async ({
  page,
}) => {
  await openSaved(page);
  await expect(
    page.getByText("NEXT-DATE CAREER WEEK", { exact: true }),
  ).toBeVisible();
  await page
    .getByRole("button", { name: "Resume current career for free" })
    .click();
  await expect(
    page.getByRole("heading", { name: "Manager's office", exact: true }),
  ).toBeVisible();
  expect((await control(page)).calls.map((call) => call.action)).toEqual([
    "localLibrary",
    "resumeLocalCareer",
  ]);
});
test("opening inbox uses one explicit real Keep Open, then actual native advice", async ({
  page,
}) => {
  await openSaved(page);
  await page
    .getByRole("button", { name: "Resume current career for free" })
    .click();
  const callsBeforeInbox = (await control(page)).calls;
  await page.locator("#next-required-step-button-top").click();
  expect((await control(page)).calls).toEqual(callsBeforeInbox);
  await page
    .getByRole("button", {
      name: "Keep offers open & return to office",
      exact: true,
    })
    .click();
  await expect
    .poll(
      async () =>
        (await control(page)).calls.filter(
          (call) => call.action === "keepLocalOffersOpen",
        ).length,
    )
    .toBe(1);
  await page
    .getByRole("button", { name: /^3.*team|team selection/i })
    .first()
    .click();
  await page
    .getByRole("button", { name: /assistant.*team|auto.*select/i })
    .click();
  await expect
    .poll(
      async () =>
        (await control(page)).calls.filter(
          (call) => call.action === "localTeamAdvice",
        ).length,
    )
    .toBe(1);
  expect((await control(page)).unexpectedFetches).toEqual([]);
});
test("deferred saved Resume cannot install after Save Room navigation", async ({
  page,
}) => {
  await openSaved(page, "&defer=resumeLocalCareer");
  await page
    .getByRole("button", { name: "Resume current career for free" })
    .click();
  await page.evaluate(() => {
    location.hash = "/manual";
  });
  await page.evaluate(() =>
    (
      window as unknown as { __localCapture: { release: () => void } }
    ).__localCapture.release(),
  );
  await expect(
    page.getByRole("heading", { name: "Manager's office", exact: true }),
  ).toHaveCount(0);
});
test("timers and global keys do not submit local gameplay instructions", async ({
  page,
}) => {
  await openSaved(page);
  await page.clock.install();
  const before = (await control(page)).calls;
  await page.clock.fastForward(20_000);
  await page.keyboard.press("Enter");
  await page.keyboard.press("Space");
  expect((await control(page)).calls).toEqual(before);
  expect((await control(page)).unexpectedFetches).toEqual([]);
});
// Actual create resolver, paid Load mapping, compact recovery and missing fault/choice
// variants remain explicit open gates until their genuine native capture is supplied.

async function startActualFirstFriendly(page: Page) {
  await openSaved(page);
  await page
    .getByRole("button", { name: "Resume current career for free" })
    .click();
  const callsBeforeInbox = (await control(page)).calls;
  await page.locator("#next-required-step-button-top").click();
  expect((await control(page)).calls).toEqual(callsBeforeInbox);
  await page
    .getByRole("button", {
      name: "Keep offers open & return to office",
      exact: true,
    })
    .click();
  await page.getByRole("button", { name: /^3.*team/i }).click();
  await page
    .getByRole("button", { name: "ASSISTANT TEAM ADVICE", exact: true })
    .click();
  await page.getByRole("button", { name: "PLAY MATCH", exact: true }).click();
  expect(
    (await control(page)).calls.filter(
      (call) => call.action === "playLocalFirstFriendly",
    ),
  ).toHaveLength(0);
  await page
    .getByRole("button", { name: "NEXT >> LINE UPS >>", exact: true })
    .click();
  await expect(
    page.getByRole("button", { name: "START MATCH ▶", exact: true }),
  ).toBeVisible();
  expect(
    (await control(page)).calls.filter(
      (call) => call.action === "playLocalFirstFriendly",
    ),
  ).toHaveLength(1);
  await page
    .getByRole("button", { name: "START MATCH ▶", exact: true })
    .click();
  await expect(
    page.getByRole("region", { name: "Full match player" }),
  ).toBeVisible();
}
async function playActualFirstFriendly(page: Page) {
  await startActualFirstFriendly(page);
  await page.getByRole("button", { name: "MAX SPEED", exact: true }).click();
  await expect(
    page.getByRole("region", { name: "Full time summary" }),
  ).toBeVisible({ timeout: 90_000 });
}
test("actual full renderer then explicit weekly and exactly one acknowledgement", async ({
  page,
}) => {
  test.setTimeout(150_000);
  await playActualFirstFriendly(page);
  await page.clock.install();
  await page.clock.fastForward(20_000);
  expect(
    (await control(page)).calls.filter(
      (call) =>
        call.action === "processLocalWeekly" ||
        call.action === "acknowledgeLocalWeekly",
    ),
  ).toEqual([]);
  await page.locator("#next-required-step-button-top").click();
  await expect(
    page.getByText("THE GAFFER · WEEKLY ACCOUNTS", { exact: true }),
  ).toBeVisible();
  expect(
    (await control(page)).calls.filter(
      (call) => call.action === "processLocalWeekly",
    ),
  ).toHaveLength(1);
  expect(
    (await control(page)).calls.filter(
      (call) => call.action === "acknowledgeLocalWeekly",
    ),
  ).toHaveLength(0);
  await page.locator("#next-required-step-button-top").click();
  await expect
    .poll(
      async () =>
        (await control(page)).calls.filter(
          (call) => call.action === "acknowledgeLocalWeekly",
        ).length,
    )
    .toBe(1);
  expect(
    (await control(page)).calls.filter(
      (call) => call.action === "acknowledgeLocalWeekly",
    ),
  ).toHaveLength(1);
  await completeActualChoices(page, "weekly-ack-required-choices", "generated-required-choice-");
});

test("unsupported financial and transfer controls stay disabled before invocation", async ({
  page,
}) => {
  await openSaved(page);
  await page
    .getByRole("button", { name: "Resume current career for free" })
    .click();
  const created = stages.find((stage) => stage.id === "created-career")!.reply
    .value;
  const callsBefore = (await control(page)).calls;
  await page.evaluate((id: string) => {
    location.hash = `/career/${id}/finance`;
  }, created.career.id);
  await expect(
    page.getByRole("button", { name: "INCREASE WAGE BUDGET", exact: true }),
  ).toBeDisabled();
  await page.evaluate((id: string) => {
    location.hash = `/career/${id}/market`;
  }, created.career.id);
  const listButtons = page.getByRole("button", { name: "LIST", exact: true });
  if (await listButtons.count())
    await expect(listButtons.first()).toBeDisabled();
  expect((await control(page)).calls).toEqual(callsBefore);
});

test("actual uncertain paid Load offers explicit free499 Resume without resubmission", async ({
  page,
}) => {
  await page.goto(
    "/e2e/local-game.html?libraryStage=paid-load-origin-current-library&resumeStage=post-load-free-reconciliation",
  );
  await page
    .getByRole("button", { name: "Load career · 1 local credit", exact: true })
    .click();
  await expect(
    page.getByText(
      "The local save outcome is unknown. Refresh for free before another instruction.",
      { exact: true },
    ),
  ).toBeVisible();
  await expect(
    page.getByRole("button", {
      name: "Load career · 1 local credit",
      exact: true,
    }),
  ).toBeDisabled();
  expect((await control(page)).calls.map((call) => call.action)).toEqual([
    "localLibrary",
    "loadLocalCareer",
  ]);
  await page
    .getByRole("button", {
      name: "Resume current career for free",
      exact: true,
    })
    .click();
  await expect(page.locator(".credit-box strong")).toHaveText("499");
  expect((await control(page)).calls.map((call) => call.action)).toEqual([
    "localLibrary",
    "loadLocalCareer",
    "resumeLocalCareer",
  ]);
});
test("actual separate pending next finishes only after explicit original Finish", async ({
  page,
}) => {
  await page.goto(
    "/e2e/local-game.html?libraryStage=next-2-restart-original-pending-library",
  );
  await expect(
    page.getByRole("button", {
      name: "Finish saved local action",
      exact: true,
    }),
  ).toBeVisible();
  expect((await control(page)).calls).toEqual([{ action: "localLibrary" }]);
  await page
    .getByRole("button", { name: "Finish saved local action", exact: true })
    .click();
  await expect(
    page.getByRole("button", { name: "START MATCH ▶", exact: true }),
  ).toBeVisible();
  await expect(page.locator(".credit-box strong")).toHaveText("500");
  expect((await control(page)).calls.map((call) => call.action)).toEqual([
    "localLibrary",
    "finishLocalPendingAction",
  ]);
});
test("actual new-document restart preserves draft scope without reloading", async ({
  page,
}) => {
  const restart = stages.find(
    (stage) => stage.id === "office-restart-current-library",
  )!.reply.value;
  const first = stages.find((stage) => stage.id === "healthy-current-library")!
    .reply.value;
  expect(restart.draftScope).toBe(first.draftScope);
  expect(restart.viewEpoch).not.toBe(first.viewEpoch);
  await page.goto(
    "/e2e/local-game.html?libraryStage=office-restart-current-library&resumeStage=office-free-restart",
  );
  await page
    .getByRole("button", {
      name: "Resume current career for free",
      exact: true,
    })
    .click();
  await expect(
    page.getByRole("heading", { name: "Manager's office", exact: true }),
  ).toBeVisible();
  expect((await control(page)).calls.map((call) => call.action)).toEqual([
    "localLibrary",
    "resumeLocalCareer",
  ]);
});
test("deferred Resume is discarded across a same-hash navigation ABA", async ({
  page,
}) => {
  await openSaved(page, "&defer=resumeLocalCareer");
  await page
    .getByRole("button", { name: "Resume current career for free" })
    .click();
  await page.evaluate(() => {
    location.hash = "/manual";
  });
  await page.evaluate(() => {
    location.hash = "";
  });
  await page.evaluate(() =>
    (
      window as unknown as { __localCapture: { release: () => void } }
    ).__localCapture.release(),
  );
  await expect(
    page.getByRole("heading", { name: "Manager's office", exact: true }),
  ).toHaveCount(0);
  expect((await control(page)).calls.map((call) => call.action)).toEqual([
    "localLibrary",
    "resumeLocalCareer",
  ]);
});

test("career form controls use a mobile font floor without restricting zoom", async ({
  page,
}) => {
  await page.setViewportSize({ width: 375, height: 812 });
  await page.goto("/e2e/local-game.html?libraryStage=empty-library-and-setup");
  await expect(page.getByLabel("CAREER NAME", { exact: true })).toBeVisible();
  await page.getByRole("button", { name: /CHOOSE CLUB/ }).click();
  const setup = stages.find((stage) => stage.id === "empty-library-and-setup")!
    .reply.value.setup;
  const custom = setup.clubOptions.find(
    (club: { kind: string; playable: boolean }) =>
      club.kind === "customName" && club.playable,
  );
  expect(
    custom,
    "The custom option must come from the genuine native setup",
  ).toBeDefined();
  const country = setup.countryOptions.find(
    (country: { playable: boolean }) => country.playable,
  );
  await page
    .getByRole("combobox", { name: "COUNTRY", exact: true })
    .selectOption(country.optionID);
  await page
    .getByRole("combobox", { name: "LEAGUE", exact: true })
    .selectOption(custom.division);
  await page
    .getByRole("combobox", { name: "CLUB", exact: true })
    .selectOption(custom.optionID);
  await expect(
    page.getByLabel("CUSTOM CLUB NAME", { exact: true }),
  ).toBeVisible();
  const controls = page.locator(".new-career input, .new-career select");
  const sizes = await controls.evaluateAll((nodes) =>
    nodes.map((node) => Number.parseFloat(getComputedStyle(node).fontSize)),
  );
  expect(sizes).toHaveLength(5);
  expect(sizes.every((size) => size >= 16)).toBe(true);
  await expect(page.locator('meta[name="viewport"]')).not.toHaveAttribute(
    "content",
    /user-scalable\s*=\s*no|maximum-scale/i,
  );
  await page.addStyleTag({ content: ".new-career label { font-size: 24px; }" });
  await expect(page.getByLabel("CAREER NAME", { exact: true })).toHaveCSS(
    "font-size",
    "24px",
  );
  expect((await control(page)).calls).toEqual([{ action: "localLibrary" }]);
});

test("deferred real native action exposes waiting feedback until its reply", async ({
  page,
}) => {
  await openSaved(page, "&defer=resumeLocalCareer");
  await page
    .getByRole("button", {
      name: "Resume current career for free",
      exact: true,
    })
    .click();
  await expect(page.locator(".status-line")).toHaveText(
    "Working on your local career… Please wait.",
  );
  await expect(
    page.getByRole("button", {
      name: "Resume current career for free",
      exact: true,
    }),
  ).toBeDisabled();
  await expect(
    page.getByRole("button", {
      name: "Refresh local save room for free",
      exact: true,
    }),
  ).toBeDisabled();
  await expect(page.locator(".new-career")).toHaveAttribute(
    "aria-busy",
    "true",
  );
  await expect(
    page.getByRole("button", { name: "PLEASE WAIT…", exact: true }),
  ).toBeDisabled();
  expect((await control(page)).calls.map((call) => call.action)).toEqual([
    "localLibrary",
    "resumeLocalCareer",
  ]);
  await page.evaluate(() =>
    (
      window as unknown as { __localCapture: { release: () => void } }
    ).__localCapture.release(),
  );
  await expect(
    page.getByRole("heading", { name: "Manager's office", exact: true }),
  ).toBeVisible();
  await expect(page.locator(".status-line")).toHaveText("Local career ready.");
  expect((await control(page)).calls.map((call) => call.action)).toEqual([
    "localLibrary",
    "resumeLocalCareer",
  ]);
});

test("genuine playback controls share pause and preserve selected speed", async ({
  page,
}) => {
  await page.setViewportSize({ width: 375, height: 812 });
  await page.clock.install();
  await page.addInitScript(() => {
    const completions: string[] = [];
    Object.defineProperty(window, "__playbackCompletions", {
      value: completions,
    });
    const original = Storage.prototype.removeItem;
    Storage.prototype.removeItem = function (key: string) {
      if (this === window.sessionStorage && key.startsWith("gaffer-playback-"))
        completions.push(key);
      return original.call(this, key);
    };
  });
  await startActualFirstFriendly(page);
  const callsAtStart = (await control(page)).calls;
  const mobile = page.locator(".mobile-match-bar");
  const desktop = page.locator(".playback-controls");
  const toggle = desktop.locator("button").first();
  const speed = page.getByRole("combobox", {
    name: "Mobile playback speed",
    exact: true,
  });
  const view = () =>
    page.locator(".match-centre").evaluate((root) => ({
      score: root.querySelector(".match-score-value")?.textContent,
      minute: root.querySelector(".match-score time")?.textContent,
      commentary: [...root.querySelectorAll(".live-commentary li")].map(
        (node) => node.textContent,
      ),
      positions: [
        ...root.querySelectorAll(".retro-match-player, .match-ball"),
      ].map((node) => node.getAttribute("style")),
    }));
  await mobile
    .getByRole("button", { name: "Pause match playback", exact: true })
    .click();
  const paused = await view();
  expect(paused.positions.length).toBeGreaterThan(20);
  for (const value of [2, 3, 16]) {
    await desktop
      .getByRole("button", {
        name: value === 16 ? "MAX SPEED" : `${value}×`,
        exact: true,
      })
      .click();
    await expect(
      mobile.getByRole("button", {
        name: "Resume match playback",
        exact: true,
      }),
    ).toBeVisible();
    await expect(toggle).toHaveText("▶ PLAY");
    await expect(speed).toHaveValue(String(value));
    await page.clock.runFor(2000);
    expect(await view()).toEqual(paused);
  }
  await speed.selectOption("3");
  await page.clock.runFor(2000);
  expect(await view()).toEqual(paused);
  await expect(
    desktop.getByRole("button", { name: "3×", exact: true }),
  ).toHaveAttribute("aria-pressed", "true");
  await desktop.getByRole("button", { name: "2×", exact: true }).click();
  await mobile
    .getByRole("button", { name: "Resume match playback", exact: true })
    .click();
  await expect(toggle).toHaveText("Ⅱ PAUSE");
  await expect(speed).toHaveValue("2");
  await page.clock.runFor(2000);
  expect(await view()).not.toEqual(paused);
  await toggle.click();
  await expect(
    mobile.getByRole("button", { name: "Resume match playback", exact: true }),
  ).toBeVisible();
  await expect(speed).toHaveValue("2");
  const pausedAtTwo = await view();
  await page.clock.runFor(2000);
  expect(await view()).toEqual(pausedAtTwo);
  await toggle.click();
  await expect(
    mobile.getByRole("button", { name: "Pause match playback", exact: true }),
  ).toBeVisible();
  await speed.selectOption("3");
  await expect(toggle).toHaveText("Ⅱ PAUSE");
  await desktop.getByRole("button", { name: "MAX SPEED", exact: true }).click();
  await expect(speed).toHaveValue("16");
  await expect(
    mobile.getByRole("button", { name: "Pause match playback", exact: true }),
  ).toBeVisible();
  await page.clock.runFor(120_000);
  await expect(
    page.getByRole("region", { name: "Full time summary", exact: true }),
  ).toBeVisible();
  await page.clock.runFor(20_000);
  const completions = await page.evaluate(
    () =>
      (window as unknown as { __playbackCompletions: string[] })
        .__playbackCompletions,
  );
  expect(completions).toHaveLength(1);
  expect((await control(page)).calls).toEqual(callsAtStart);
  expect((await control(page)).unexpectedFetches).toEqual([]);
});

async function settleSaveRoomEvents(page: Page) {
  await page.evaluate(
    () =>
      new Promise<void>((resolve) =>
        requestAnimationFrame(() => requestAnimationFrame(() => resolve())),
      ),
  );
}
async function openDeferredSaveRoom(page: Page, negative = "") {
  await openSaved(
    page,
    `&defer=localLibrary&urlToken=a%2Fb%20c${negative ? `&negative=${negative}` : ""}`,
  );
  await page
    .getByRole("button", {
      name: "Resume current career for free",
      exact: true,
    })
    .click();
  await expect(
    page.getByRole("heading", { name: "Manager's office", exact: true }),
  ).toBeVisible();
  await settleSaveRoomEvents(page);
  expect((await control(page)).calls.map((call) => call.action)).toEqual([
    "localLibrary",
    "resumeLocalCareer",
  ]);
}
async function releaseSaveRoomRead(page: Page) {
  await page.evaluate(() =>
    (
      window as unknown as { __localCapture: { release: () => void } }
    ).__localCapture.release(),
  );
  await expect.poll(async () => (await control(page)).stages.length).toBe(3);
  await settleSaveRoomEvents(page);
}
test("Save Room applies its genuine deferred Library after navigation settles", async ({
  page,
}) => {
  await openDeferredSaveRoom(page);
  const before = await page.evaluate(() => {
    history.replaceState({ retainedMarker: "native-document-state" }, "");
    return {
      path: location.pathname,
      query: location.search,
      href: location.href.replace(/#.*$/, ""),
      state: history.state,
    };
  });
  await page
    .getByRole("button", { name: "ESC Save room", exact: true })
    .click();
  await expect.poll(async () => (await control(page)).calls.length).toBe(3);
  await settleSaveRoomEvents(page);
  await releaseSaveRoomRead(page);
  await expect(page.locator(".career-cards article")).toHaveCount(1);
  await expect(
    page.getByRole("heading", { name: stages.find((stage) => stage.id === "created-career")!.reply.value.career.name, exact: true }),
  ).toBeVisible();
  await expect(
    page.getByText("NEXT-DATE CAREER WEEK", { exact: true }),
  ).toBeVisible();
  await expect(page.locator(".status-line")).toHaveText("Local careers ready.");
  await expect(page.locator(".credit-box strong")).toHaveText("500");
  expect(
    await page.evaluate(() => ({
      path: location.pathname,
      query: location.search,
      href: location.href,
      state: history.state,
    })),
  ).toEqual(before);
  expect((await control(page)).calls.map((call) => call.action)).toEqual([
    "localLibrary",
    "resumeLocalCareer",
    "localLibrary",
  ]);
});
test("Save Room history failure preserves the view and sends no Library read", async ({
  page,
}) => {
  await openDeferredSaveRoom(page);
  const before = page.url(),
    errors: string[] = [];
  page.on("pageerror", (error) => errors.push(error.message));
  await page.evaluate(() => {
    history.replaceState = () => {
      throw new DOMException(
        "Blocked fragment rewrite in test",
        "SecurityError",
      );
    };
  });
  await page
    .getByRole("button", { name: "ESC Save room", exact: true })
    .click();
  await expect(page.locator(".status-line")).toHaveText(
    "The Save Room could not be opened. Your current view has been preserved.",
  );
  await expect(
    page.getByRole("heading", { name: "Manager's office", exact: true }),
  ).toBeVisible();
  expect(page.url()).toBe(before);
  expect((await control(page)).calls.map((call) => call.action)).toEqual([
    "localLibrary",
    "resumeLocalCareer",
  ]);
  expect(errors).toEqual([]);
});
test("Save Room still discards a delayed Library across hash ABA", async ({
  page,
}) => {
  await openDeferredSaveRoom(page);
  await page
    .getByRole("button", { name: "ESC Save room", exact: true })
    .click();
  await expect.poll(async () => (await control(page)).calls.length).toBe(3);
  await page.evaluate(() => {
    location.hash = "/manual";
  });
  await settleSaveRoomEvents(page);
  await page.evaluate(() => {
    location.hash = "";
  });
  await settleSaveRoomEvents(page);
  await releaseSaveRoomRead(page);
  await expect(page.locator(".career-cards article")).toHaveCount(0);
  expect((await control(page)).calls.map((call) => call.action)).toEqual([
    "localLibrary",
    "resumeLocalCareer",
    "localLibrary",
  ]);
});
for (const negative of ["changed-account", "changed-view"]) {
  test(`Save Room blocks a delayed Library with ${negative} echo`, async ({
    page,
  }) => {
    await openDeferredSaveRoom(page, negative);
    await page
      .getByRole("button", { name: "ESC Save room", exact: true })
      .click();
    await expect.poll(async () => (await control(page)).calls.length).toBe(3);
    await settleSaveRoomEvents(page);
    await releaseSaveRoomRead(page);
    await expect(
      page.getByRole("heading", { name: "Game connection", exact: true }),
    ).toBeVisible();
    await expect(page.locator(".career-cards article")).toHaveCount(0);
    expect((await control(page)).calls.map((call) => call.action)).toEqual([
      "localLibrary",
      "resumeLocalCareer",
      "localLibrary",
    ]);
  });
}

for (const fixtureIndex of [-3, -2, -1]) {
  test(`actual R4 next friendly ${fixtureIndex} uses explicit native kickoff and weekly`, async ({
    page,
  }) => {
    test.setTimeout(150_000);
    const entry = Object.entries(semanticRequests).find(
      ([id, request]) =>
        request.action === "playLocalNextFriendly" &&
        request.fixtureIndex === fixtureIndex && stages.some((stage) => stage.id === id && stage.reply.kind === "snapshot"),
    );
    if (!entry)
      throw new Error(
        "Actual next request/capture missing; no fabricated positive",
      );
    const [resultID, request] = entry,
      result = stages.find((stage) => stage.id === resultID)!;
    const before = stages.find(
      (stage) =>
        stage.reply.kind === "snapshot" &&
        stage.reply.value.accountRevision === request.expectedAccountRevision &&
        stage.reply.value.career.id === request.careerID &&
        stage.reply.value.nativeAccountEpoch ===
          result.reply.value.nativeAccountEpoch &&
        stage.reply.value.viewEpoch === result.reply.value.viewEpoch &&
        stage.reply.value.continuation === "office" &&
        stage.reply.value.capabilities.playNextFriendly === true,
    );
    const library = stages.find(
      (stage) =>
        stage.reply.kind === "library" &&
        stage.reply.value.accountRevision === request.expectedAccountRevision &&
        stage.reply.value.currentCareerID === request.careerID &&
        stage.reply.value.nativeAccountEpoch ===
          result.reply.value.nativeAccountEpoch &&
        stage.reply.value.viewEpoch === result.reply.value.viewEpoch,
    );
    if (!before || !library)
      throw new Error(
        "Genuine ready-current Library/Snapshot pair required; no reconstructed bootstrap",
      );
    await page.goto(
      `/e2e/local-game.html?libraryStage=${encodeURIComponent(library.id)}&resumeStage=${encodeURIComponent(before.id)}`,
    );
    await page
      .getByRole("button", {
        name: "Resume current career for free",
        exact: true,
      })
      .click();
    await page.getByRole("button", { name: /^3.*team/i }).click();
    await page
      .getByRole("button", { name: "ASSISTANT TEAM ADVICE", exact: true })
      .click();
    await page.getByRole("button", { name: "PLAY MATCH", exact: true }).click();
    expect(
      (await control(page)).calls.filter(
        (call) => call.action === "playLocalNextFriendly",
      ),
    ).toHaveLength(0);
    await page
      .getByRole("button", { name: "NEXT >> LINE UPS >>", exact: true })
      .click();
    await expect(
      page.getByRole("button", { name: "START MATCH ▶", exact: true }),
    ).toBeVisible();
    const playCalls = (await control(page)).calls.filter(
      (call) => call.action === "playLocalNextFriendly",
    );
    expect(playCalls).toHaveLength(1);
    expect(playCalls[0].fixtureIndex).toBe(fixtureIndex);
    expect(
      (await control(page)).calls.some(
        (call) =>
          call.action === "playLocalFirstFriendly" ||
          call.action === "loadLocalCareer",
      ),
    ).toBe(false);
    await page
      .getByRole("button", { name: "START MATCH ▶", exact: true })
      .click();
    await expect(
      page.getByRole("region", { name: "Full match player", exact: true }),
    ).toBeVisible();
    await page.getByRole("button", { name: "MAX SPEED", exact: true }).click();
    await expect(
      page.getByRole("region", { name: "Full time summary", exact: true }),
    ).toBeVisible({ timeout: 90_000 });
    expect(
      (await control(page)).calls.filter(
        (call) => call.action === "processLocalWeekly",
      ),
    ).toHaveLength(0);
    await page.locator("#next-required-step-button-top").click();
    await expect(
      page.getByText("THE GAFFER · WEEKLY ACCOUNTS", { exact: true }),
    ).toBeVisible();
    expect(
      (await control(page)).calls.filter(
        (call) => call.action === "processLocalWeekly",
      ),
    ).toHaveLength(1);
    expect(
      (await control(page)).calls.filter(
        (call) => call.action === "acknowledgeLocalWeekly",
      ),
    ).toHaveLength(0);
    await page.locator("#next-required-step-button-top").click();
    await expect
      .poll(
        async () =>
          (await control(page)).calls.filter(
            (call) => call.action === "acknowledgeLocalWeekly",
          ).length,
      )
      .toBe(1);
    await completeActualChoices(page, `next-${fixtureIndex + 5}-weekly-ack-required-choices`, `next-${fixtureIndex + 5}-required-choice-`);
    expect((await control(page)).unexpectedFetches).toEqual([]);
  });
}


test("actual final contextC free reopen preserves499 and blocks a fifth match", async ({ page }) => {
  const library = stages.find((stage) => stage.id === "all-four-restart-current-library")!.reply.value;
  const office = stages.find((stage) => stage.id === "all-four-free-restart")!.reply.value;
  expect(library.accountRevision).toBe(66);
  expect(office.capabilities.playFirstFriendly).toBe(false);
  expect(office.capabilities.playNextFriendly).toBe(false);
  await page.goto("/e2e/local-game.html?libraryStage=all-four-restart-current-library&resumeStage=all-four-free-restart");
  await page.getByRole("button", { name: "Resume current career for free", exact: true }).click();
  await expect(page.getByRole("heading", { name: "Manager's office", exact: true })).toBeVisible();
  await expect(page.locator(".credit-box strong")).toHaveText("499");
  await page.getByRole("button", { name: /^3.*team/i }).click();
  await expect(page.getByRole("button", { name: "PLAY MATCH", exact: true })).toBeDisabled();
  expect((await control(page)).calls.map((call) => call.action)).toEqual(["localLibrary", "resumeLocalCareer"]);
  expect((await control(page)).unexpectedFetches).toEqual([]);
});
