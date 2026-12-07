import { expect, test, type Page } from "@playwright/test";

function holdSaveResponse() {
  let release!: () => void;
  const wait = new Promise<void>((resolve) => {
    release = resolve;
  });
  return { wait, release };
}

async function mockCareer(
  page: Page,
  neutral = false,
  retirementNews: string[] = [],
  expiredContracts = true,
  completesSeason = false,
  missingSeasonReview = false,
  failFirstMatch = false,
  loseRenewalResponse = false,
  clubInterested = true,
  academyReview = false,
  summerTraining = false,
) {
  const pageErrors: string[] = [];
  let matchRequestCount = 0;
  let accountRequestCount = 0;
  let jobOffer: { offer_id: string; club_name: string } | null = null;
  let jobOutcome: string | null = null;
  let academyPending = academyReview;
  let renewed = false;
  let renewedWage = 400000;
  let renewedGames = 0;
  let completedTrainingWeeks = 0;
  page.on("pageerror", (error) => pageErrors.push(error.message));
  const players = Array.from({ length: 20 }, (_, index) => ({
    selection_key: index,
    name: index === 0 ? "Alex Campbell" : `Player ${index + 1}`,
    position:
      index < 2
        ? "Goalkeeper"
        : index < 7
          ? "Centre back"
          : index < 15
            ? "Centre midfield"
            : "Striker",
    proficiency: "Natural",
    preferred_foot: "Right",
    age: 24,
    country: "England",
    valuation_minor_units: 500000000,
    skill: index === 0 ? "Superb" : "Good",
    skills: {
      Goalkeeping: index === 0 ? "Superb" : "Terrible",
      Tackling: "Good",
      Passing: "Very good",
      Technique: "Good",
      Pace: "Excellent",
      Shooting: "Not bad",
      Heading: "Good",
      Stamina: "Very good",
    },
    condition: "Excellent",
    form: "Good",
    confidence: "Very good",
    availability: index === 19 ? "Reserves" : "Available",
    squad_status: index === 19 ? "reserve" : "main",
    suspension_matches: 0,
    international_call_up: false,
    role: "First team",
    contract: "Until end of Season 3",
    statistics: { appearances: 0, goals: 0, assists: 0 },
  }));
  const listedPlayer = {
    ...players[0],
    selection_key: 90,
    name: "Aidan Kelly",
    club_name: "Sheffield Utd",
    country: "American Samoa",
    age: 35,
    skill: "Very good",
    valuation_minor_units: 240000000,
    projected_weekly_wage_minor_units: 1500000,
    listed: true,
    contract: { games_remaining: 30, weekly_wage_minor_units: 1200000 },
  };
  const freeAgent = {
    free_agent_key: "fa-1",
    name: "Veteran Forward",
    position: "Striker",
    age: 32,
    country: "England",
    skill: "Superb",
    weekly_wage_minor_units: 60000000,
    compensation_minor_units: 0,
  };
  const shortlistKeys = new Set<string>();
  const shortlist = [
    {
      key: `player-${listedPlayer.selection_key}`,
      name: listedPlayer.name,
      position: listedPlayer.position,
      condition: listedPlayer.condition,
      fee: listedPlayer.valuation_minor_units,
      weekly_wage: listedPlayer.projected_weekly_wage_minor_units,
      signing_fee: 10000000,
      agent_fee: 12000000,
      years: 3,
    },
    {
      key: `free-${freeAgent.free_agent_key}`,
      name: freeAgent.name,
      position: freeAgent.position,
      condition: "Not assessed",
      fee: freeAgent.compensation_minor_units,
      weekly_wage: freeAgent.weekly_wage_minor_units,
      signing_fee: 390000000,
      agent_fee: 312000000,
      years: 2,
    },
  ];
  await page.route("**/game/api/v1/**", async (route) => {
    const path = new URL(route.request().url()).pathname;
    if (
      path.endsWith("/economy/commands") &&
      route.request().postDataJSON()?.operation === "negotiate-free-agent"
    ) {
      await route.fulfill({
        status: 422,
        json: { error: { message: "This player will not sign for you." } },
      });
      return;
    }
    if (path.endsWith("/living-career/commands")) {
      const command = route.request().postDataJSON();
      if (command.operation === "advance-preseason-week") {
        completedTrainingWeeks++;
      }
      if (
        ["retain-trialist", "release-trialist", "sign-trialist"].includes(
          command.operation,
        )
      )
        academyPending = false;
      if (command.operation === "apply-job") {
        jobOffer = clubInterested
          ? { offer_id: "offer-test", club_name: command.club_name }
          : null;
        jobOutcome = clubInterested
          ? null
          : `${command.club_name} are not interested.`;
      }
      if (command.operation === "respond-job-offer") {
        jobOffer = null;
        jobOutcome = command.accept ? "Job accepted." : "Job declined.";
      }
    }
    if (path.endsWith("/economy/commands")) {
      accountRequestCount += 1;
      const { operation, shortlist_key: key } = route.request().postDataJSON();
      if (operation === "renew") {
        renewed = true;
        renewedWage = route.request().postDataJSON().weekly_wage_minor_units;
        renewedGames = route.request().postDataJSON().years * 52;
        if (loseRenewalResponse) {
          await route.fulfill({
            status: 503,
            headers: { "X-Request-ID": "renewal-503" },
            body: "Service unavailable",
          });
          return;
        }
      }
      if (operation === "shortlist-player") shortlistKeys.add(key);
      if (operation === "remove-shortlist-player") shortlistKeys.delete(key);
    }
    if (path.endsWith("/matches") && route.request().method() === "POST") {
      matchRequestCount += 1;
      if (failFirstMatch && matchRequestCount === 1) {
        await route.fulfill({
          status: 503,
          headers: { "X-Request-ID": "playtest-503" },
          body: "Service unavailable",
        });
        return;
      }
    }
    if (path.endsWith("/loads") && route.request().method() === "POST") {
      await route.fulfill({
        status: 200,
        contentType: "application/json",
        body: JSON.stringify({
          data: { loaded: true, balance: 49, unlimited: false },
          meta: { request_id: "test" },
        }),
      });
      return;
    }
    if (
      path.endsWith("/matches/live-management") &&
      route.request().method() === "POST"
    ) {
      const command = route.request().postDataJSON() as {
        operation: "set-formation" | "substitution";
        expected_version: number;
        formation: string;
        lineup: number[];
        tactics: Record<string, string>;
        outgoing_player_key?: number;
        incoming_player_key?: number;
      };
      const roles =
        command.formation === "4-3-3"
          ? [
              "Goalkeeper",
              "Left back",
              "Centre back",
              "Centre back",
              "Right back",
              "Centre midfield",
              "Defensive midfield",
              "Centre midfield",
              "Left wing",
              "Centre forward",
              "Right wing",
            ]
          : [
              "Goalkeeper",
              "Left back",
              "Centre back",
              "Centre back",
              "Right back",
              "Left midfield",
              "Centre midfield",
              "Centre midfield",
              "Right midfield",
              "Centre forward",
              "Striker",
            ];
      const outgoingName = players.find(
        (player) => player.selection_key === command.outgoing_player_key,
      )?.name;
      await route.fulfill({
        status: 200,
        contentType: "application/json",
        body: JSON.stringify({
          data: {
            version: command.expected_version + 1,
            formation: command.formation,
            tactics: command.tactics,
            substitutions_used: command.operation === "substitution" ? 1 : 0,
            lineup: command.lineup.map((selectionKey, index) => {
              const player = players[selectionKey];
              return {
                selection_key: selectionKey,
                name: player.name,
                engine_name:
                  selectionKey === command.incoming_player_key
                    ? outgoingName
                    : player.name,
                position: player.position,
                assigned_role: roles[index],
                suitability: "Natural",
                skill: player.skill,
              };
            }),
          },
          meta: { request_id: "test" },
        }),
      });
      return;
    }
    const data =
      path.endsWith("/matches") && route.request().method() === "POST"
        ? {
            match: {
              fixture_index: 0,
              season_completed: completesSeason,
              season_advanced: completesSeason,
              season_review:
                completesSeason && !missingSeasonReview
                  ? {
                      season: 1,
                      next_season: 2,
                      board_grace_matches: 10,
                      club_name: "My Club",
                      division: "Premier League",
                      position: 20,
                      points: 20,
                      relegated: true,
                      reputation_change: -10,
                      transfer_budget_minor_units: 38560000,
                      wage_budget_minor_units: 5000000,
                    }
                  : undefined,
              home_club: neutral ? "City" : "My Club",
              away_club: "Albion",
              home_goals: 1,
              away_goals: 0,
              competition: neutral ? "League Cup" : "Premier League",
              competition_round: 1,
              match_week: 1,
              playback_mode: route.request().postDataJSON().playback_mode,
              neutral_final: neutral,
              board_review: neutral
                ? null
                : {
                    stage: "backed",
                    season: 1,
                    week: 2,
                    detail:
                      "The chairman has given the manager a full vote of confidence. The manager’s future will be reviewed after Week 2.",
                  },
              man_of_the_match: {
                player_name: "Alex Campbell",
                rating_tenths: 80,
              },
              ratings: [{ player_name: "Alex Campbell", rating_tenths: 80 }],
              statistics: {
                home: { possession: 55, shots: 5, shots_on_target: 2 },
                away: { possession: 45, shots: 3, shots_on_target: 1 },
              },
              lineups: {
                home: players.slice(0, 11).map((player) => ({
                  name: player.name,
                  position: player.position,
                })),
                away: players.slice(0, 11).map((player, index) => ({
                  name: `Albion ${index + 1}`,
                  position: player.position,
                })),
              },
              timeline: [
                {
                  action_id: "A001",
                  minute: 3,
                  period: "first-half",
                  side: "home",
                  club_name: "My Club",
                  player_name: "Alex Campbell",
                  zone: "middle third",
                  restart: null,
                  outcome: "build-up",
                  importance: "routine",
                  commentary: "My Club build through the middle third.",
                },
                {
                  action_id: "A002",
                  minute: 9,
                  period: "first-half",
                  side: "home",
                  club_name: "My Club",
                  player_name: "Alex Campbell",
                  zone: "penalty area",
                  restart: null,
                  outcome: "goal",
                  importance: "critical",
                  commentary: "Alex Campbell scores for My Club!",
                },
              ],
            },
          }
        : path.endsWith("/careers")
          ? {
              careers: [
                {
                  id: 1,
                  name: "Saturday Job",
                  club_name: "My Club",
                  season: 1,
                  game_week: 1,
                  version: 1,
                  last_saved_at: null,
                  recovery_status: "healthy",
                  manual_saves: [],
                },
              ],
            }
          : path.endsWith("/career-setup")
            ? {
                countries: [
                  { code: "EU", name: "Europe", playable: true },
                  { code: "EN", name: "England", playable: true },
                ],
                leagues: [
                  {
                    name: "Euro Super League",
                    country: "Europe",
                    clubs: [{ name: "Ajax", reputation: "Continental" }],
                  },
                  {
                    name: "Premier League",
                    country: "England",
                    clubs: [{ name: "My Club", reputation: "World" }],
                  },
                ],
              }
            : path.endsWith("/commerce/catalogue")
              ? {
                  enabled: false,
                  provider: "stripe",
                  products: [],
                  terms: {
                    price_display: "Prices include applicable taxes.",
                    refunds: "Digital purchases are non-refundable.",
                  },
                }
              : path.endsWith("/me/credits")
                ? { balance: 50, unlimited: false }
                : path.endsWith("/football/club")
                  ? {
                      club: {
                        name: "My Club",
                        division:
                          completesSeason && matchRequestCount > 0
                            ? "Championship"
                            : "Premier League",
                        reputation: "World",
                        stadium_capacity: 42000,
                      },
                    }
                  : path.endsWith("/football/squad")
                    ? {
                        club_name: "My Club",
                        main_squad_limit: 25,
                        overall_squad_limit: 35,
                        main_squad_count: 25,
                        reserve_squad_count: 1,
                        players: renewed
                          ? players.map((player) =>
                              player.selection_key === 1
                                ? {
                                    ...player,
                                    contract: `${renewedGames} games remaining`,
                                  }
                                : player,
                            )
                          : players,
                      }
                    : path.endsWith("/football/divisions")
                      ? {
                          divisions: [
                            {
                              name: "Premier League",
                              table: [
                                {
                                  club_name: "My Club",
                                  played: 0,
                                  won: 0,
                                  drawn: 0,
                                  lost: 0,
                                  goals_for: 0,
                                  goals_against: 0,
                                  points: 0,
                                },
                                {
                                  club_name: "Albion",
                                  played: 0,
                                  won: 0,
                                  drawn: 0,
                                  lost: 0,
                                  goals_for: 0,
                                  goals_against: 0,
                                  points: 0,
                                },
                              ],
                            },
                          ],
                        }
                      : path.endsWith("/football/fixtures")
                        ? {
                            fixtures: [
                              {
                                fixture_index: 0,
                                competition: summerTraining
                                  ? "Pre-season friendly"
                                  : neutral
                                    ? "League Cup"
                                    : "Premier League",
                                round: 1,
                                date: "2026-08-08",
                                home_club: neutral ? "City" : "My Club",
                                away_club: "Albion",
                                home_goals: matchRequestCount > 0 ? 1 : null,
                                away_goals: matchRequestCount > 0 ? 0 : null,
                                watchable_final: neutral,
                                playable: true,
                              },
                              ...(completesSeason && matchRequestCount > 0
                                ? [
                                    {
                                      fixture_index: 1,
                                      competition: "Friendly",
                                      round: 1,
                                      date: "2027-07-01",
                                      home_club: "My Club",
                                      away_club: "Albion",
                                      home_goals: null,
                                      away_goals: null,
                                      playable: true,
                                    },
                                  ]
                                : []),
                            ],
                          }
                        : path.endsWith("/living-career") ||
                            path.endsWith("/living-career/commands")
                          ? {
                              manager: {
                                status: "employed",
                                club_name: "My Club",
                                reputation: { results: "Local" },
                                seasons: 0,
                                matches: 0,
                                wins: 0,
                                trophies: 0,
                                history: [
                                  {
                                    season: 1,
                                    club_name: "Former Club",
                                    division: "Championship",
                                    position: 2,
                                    points: 82,
                                    squad_statistics_recorded: true,
                                    squad_snapshot: [
                                      {
                                        name: "Retired Forward",
                                        position: "Striker",
                                        age: 38,
                                        skill: "Good",
                                        stats: [12, 2, 5, 3, 72],
                                      },
                                    ],
                                  },
                                ],
                              },
                              board: {
                                objective: "Build a stable league campaign",
                                confidence: 65,
                                warning: null,
                                dismissed: false,
                                chairman: {
                                  name: "Chairman",
                                  wealth: "Local businessman",
                                  attitude: "Supportive",
                                  patience: 60,
                                  ambition: 55,
                                  youth_focus: 50,
                                },
                              },
                              youth: {
                                under_18_limit: 6,
                                senior_limit: 25,
                                pending_review_count: academyPending ? 1 : 0,
                                under_18_count: 0,
                                trialists: academyPending
                                  ? [
                                      {
                                        trialist_key: "routine-youth",
                                        name: "Young Prospect",
                                        position: "Centre midfield",
                                        age: 16,
                                        country: "England",
                                        skills: players[0].skills,
                                        review_pending: true,
                                        trial_matches_remaining: 2,
                                        trial_matches_completed: 2,
                                      },
                                    ]
                                  : [],
                              },
                              stadium: {
                                capacity: 42000,
                                project: null,
                                infrastructure_reputation: "Local",
                                estimated_expansion_cost_minor_units: 425000000,
                              },
                              ai_managers: [],
                              unemployed_managers: [],
                              vacancies: [],
                              job_search: {
                                offer: jobOffer,
                                last_outcome: jobOutcome,
                                appointment_announcement: null,
                                recovery_club_name: null,
                                approaches: [],
                              },
                              manager_pressure: [],
                              manager_news: [],
                              retirement_news: retirementNews,
                              world_history: [],
                              season: 2,
                              week: 1,
                              stage:
                                summerTraining && completedTrainingWeeks < 5
                                  ? "preseason-weeks"
                                  : "pre-season",
                              close_season_week:
                                completedTrainingWeeks === 5
                                  ? 0
                                  : completedTrainingWeeks,
                              expired_contracts: [],
                            }
                          : path.endsWith("/economy") ||
                              path.endsWith("/economy/commands")
                            ? {
                                finance: {
                                  cash_minor_units: 2500000000,
                                  transfer_budget_minor_units:
                                    completesSeason && matchRequestCount > 0
                                      ? 38560000
                                      : 1500000000,
                                  wage_budget_minor_units:
                                    completesSeason && matchRequestCount > 0
                                      ? 5000000
                                      : 50000000,
                                  overdraft_limit_minor_units: 250000000,
                                  embargo: false,
                                  registration_limit: 25,
                                  squad_limit: 35,
                                  main_squad_count: 25,
                                  reserve_squad_count: 1,
                                  overall_squad_count: 26,
                                  market_tick: accountRequestCount,
                                  reserved_transfer_funds_minor_units: 0,
                                  available_transfer_funds_minor_units: 1500000000,
                                  available_wage_budget_minor_units: 50000000,
                                  wage_budget_reallocation: {
                                    eligible: false,
                                    affordable: false,
                                    weekly_shortfall_minor_units: 0,
                                    weeks_remaining: 0,
                                    cost_minor_units: 0,
                                  },
                                  budget_allocation: {
                                    weeks_remaining: 52,
                                    weekly_payroll_minor_units: 0,
                                    max_transfer_to_wage_weekly_minor_units: 28846153,
                                    max_wage_to_transfer_weekly_minor_units: 50000000,
                                  },
                                  ledger: [],
                                  last_contract_outcome: renewed
                                    ? {
                                        status: "agreed",
                                        player_name: "Paul Gilchrist",
                                        message: "Contract agreed",
                                        agreed_weekly_wage_minor_units:
                                          renewedWage,
                                        agreed_contract_years:
                                          renewedGames / 52,
                                        agreed_contract_games: renewedGames,
                                      }
                                    : undefined,
                                  pending_bids: [],
                                  free_agent_negotiations: [],
                                  transfer_history: [],
                                },
                                market: [listedPlayer],
                                shortlist: shortlist
                                  .filter(({ key }) => shortlistKeys.has(key))
                                  .map((target) => ({
                                    ...target,
                                    available: true,
                                    reserved_fee: 0,
                                  })),
                                squad_contracts:
                                  neutral || !expiredContracts
                                    ? []
                                    : [
                                        {
                                          selection_key: 1,
                                          name: "Paul Gilchrist",
                                          position: "Left back",
                                          age: 22,
                                          country: "Scotland",
                                          club_name: "My Club",
                                          valuation_minor_units: 350000000,
                                          asking_price_minor_units: 350000000,
                                          skill: "Good",
                                          listed: false,
                                          contract: {
                                            weekly_wage_minor_units:
                                              renewedWage,
                                            expires_tick: renewedGames,
                                            games_remaining: renewedGames,
                                            promised_role: "First team",
                                          },
                                          renewal: {
                                            status: "pending",
                                            expired: !renewed,
                                            attempts: 0,
                                            minimum_weekly_wage_minor_units: 300000,
                                            minimum_signing_fee_minor_units: 1950000,
                                            attempts_remaining: 3,
                                          },
                                        },
                                      ],
                                youth_players: [],
                                club_finances: {
                                  "My Club": {
                                    balance_minor_units: 2500000000,
                                    transfer_budget_minor_units: 1500000000,
                                    available_transfer_funds_minor_units: 1500000000,
                                    wage_budget_minor_units: 50000000,
                                    available_wage_budget_minor_units: 50000000,
                                    squad_value_minor_units: 10000000000,
                                  },
                                },
                                club_directory: [
                                  {
                                    name: "My Club",
                                    division: "Premier League",
                                    country: "England",
                                    reputation: "World",
                                    default_formation: "4-4-2-standard",
                                    default_tactics: {},
                                  },
                                ],
                                free_agents: [freeAgent],
                                incoming_offers: [],
                              }
                            : {
                                calendar: {
                                  season: 1,
                                  week: 1,
                                  stage: "pre-season",
                                  friendly_opponents: ["Albion"],
                                },
                                competitions: ["FA Cup", "League Cup"],
                                cups: [
                                  {
                                    name: "FA Cup",
                                    winner: null,
                                    rounds: [
                                      {
                                        round: 1,
                                        clubs: ["My Club", "Albion"],
                                      },
                                    ],
                                  },
                                  {
                                    name: "League Cup",
                                    winner: null,
                                    rounds: [],
                                  },
                                ],
                              };
    await route.fulfill({
      status: 200,
      contentType: "application/json",
      body: JSON.stringify({ data, meta: { request_id: "test" } }),
    });
  });
  return {
    players,
    pageErrors,
    matchRequests: () => matchRequestCount,
    accountRequests: () => accountRequestCount,
  };
}

test("manager opens a career and navigates the retro client by keyboard", async ({
  page,
}) => {
  const { pageErrors, matchRequests } = await mockCareer(page);
  const response = await page.goto("./");

  expect(response?.status()).toBe(200);
  await expect(
    page.getByRole("heading", { name: "Saved careers" }),
  ).toBeVisible();
  await page.getByRole("button", { name: "LOAD" }).click();
  await expect(
    page.getByRole("heading", { name: "Manager's office" }),
  ).toBeVisible();
  const topContinueButton = page.locator("#next-required-step-button-top");
  const bottomContinueButton = page.locator(
    "#next-required-step-button-bottom",
  );
  await expect(topContinueButton).toBeVisible();
  await expect(bottomContinueButton).toBeHidden();
  await expect(page.getByText("My Club v Albion")).toBeVisible();
  await page.keyboard.press("9");
  await expect(
    page.getByRole("heading", { name: "Transfer market & contracts" }),
  ).toBeVisible();
  await page.setViewportSize({ width: 390, height: 844 });
  await expect(bottomContinueButton).toBeVisible();
  await expect(bottomContinueButton).toHaveText(
    (await topContinueButton.textContent()) ?? "",
  );
  const mobileLayout: {
    viewportWidth: number;
    documentWidth: number;
    menuRight: number;
    screenRight: number;
  } = await page.evaluate(`(() => ({
    viewportWidth: window.innerWidth,
    documentWidth: document.documentElement.scrollWidth,
    menuRight: document.querySelector(".side-menu").getBoundingClientRect().right,
    screenRight: document.querySelector(".game-screen").getBoundingClientRect().right,
  }))()`);
  expect(mobileLayout.documentWidth).toBeLessThanOrEqual(
    mobileLayout.viewportWidth,
  );
  expect(mobileLayout.menuRight).toBeLessThanOrEqual(
    mobileLayout.viewportWidth,
  );
  expect(mobileLayout.screenRight).toBeLessThanOrEqual(
    mobileLayout.viewportWidth,
  );
  const marketTabs = page.locator(".market-section-tabs button");
  await expect(marketTabs).toHaveCount(7);
  const firstTab = await marketTabs.nth(0).boundingBox();
  const secondTab = await marketTabs.nth(1).boundingBox();
  const thirdTab = await marketTabs.nth(2).boundingBox();
  const fourthTab = await marketTabs.nth(3).boundingBox();
  expect(firstTab?.y).toBe(secondTab?.y);
  expect(firstTab?.y).toBe(thirdTab?.y);
  expect(fourthTab?.y).toBeGreaterThan(firstTab?.y ?? 0);
  await page.setViewportSize({ width: 1280, height: 720 });
  await page.getByRole("button", { name: "CONTRACTS", exact: true }).click();
  await expect(page.getByRole("dialog")).toHaveCount(0);
  await expect(page.getByRole("alert")).toContainText(
    "CONTRACT ACTION REQUIRED",
  );
  await page.getByRole("button", { name: "RENEW NOW" }).click();
  const contractDialog = page.getByRole("dialog", {
    name: "Paul Gilchrist",
  });
  await expect(contractDialog).toContainText("CONTRACT NEGOTIATION");
  await expect(contractDialog).toContainText("SIGNING-ON FEE");
  const spending = contractDialog.getByRole("region", {
    name: "Spending power",
  });
  await expect(spending).toContainText("Cash balance");
  await expect(spending).toContainText("Reserved bids");
  await expect(spending).toContainText("Available spending");
  await expect(contractDialog).toContainText(
    "AVAILABLE SPENDING AFTER RENEWAL",
  );
  await contractDialog.getByRole("button", { name: "CLOSE ×" }).click();
  await expect(contractDialog).not.toBeVisible();
  await page.keyboard.press("2");
  await expect(
    page.getByRole("heading", { name: "Squad & player dossier" }),
  ).toBeVisible();
  await page.setViewportSize({ width: 390, height: 844 });
  const firstSquadPlayer = page
    .getByRole("listbox", { name: "Players" })
    .getByRole("option")
    .first();
  await expect(firstSquadPlayer.locator(".squad-age-label")).toBeHidden();
  await expect(firstSquadPlayer.locator(".squad-mobile-position")).toHaveText(
    "GK ·",
  );
  await page.setViewportSize({ width: 1280, height: 720 });
  await expect(firstSquadPlayer.locator(".squad-age-label")).toBeVisible();
  await expect(firstSquadPlayer.locator(".squad-mobile-position")).toBeHidden();
  await expect(page.getByText("Superb").first()).toBeVisible();
  await page.getByRole("button", { name: "RESERVES · 1" }).click();
  await page.getByRole("option", { name: /Player 20/ }).click();
  await expect(
    page.getByRole("button", { name: "MAIN SQUAD FULL" }),
  ).toBeDisabled();
  await expect(page.getByRole("alert")).toContainText(
    "Move one player to the reserves before promoting this player",
  );
  await page.getByRole("button", { name: "VIEW MAIN SQUAD" }).click();
  await expect(
    page.getByRole("button", { name: "MAIN SQUAD · 25/25" }),
  ).toHaveAttribute("aria-pressed", "true");
  await page.keyboard.press("3");
  await expect(
    page.getByRole("heading", { name: "Team selection & tactics" }),
  ).toBeVisible();
  await expect(page.getByText("VALID XI")).toBeVisible();
  await page.getByRole("button", { name: "ASSISTANT TEAM ADVICE" }).click();
  await expect(page.getByText("WHY THE ASSISTANT CHOSE THIS XI")).toBeVisible();
  await page
    .getByRole("button", {
      name: "Goalkeeper: Alex Campbell, Superb, Natural",
    })
    .click();
  const playerTwoButton = page
    .getByLabel("Squad candidates")
    .getByRole("button", { name: /\bPlayer 2\b.*Goalkeeper/ });
  await playerTwoButton.click();
  await expect(playerTwoButton).toHaveAttribute("aria-pressed", "false");
  await expect(
    page.getByRole("button", {
      name: "Goalkeeper: Player 2, Good, Natural",
    }),
  ).toBeVisible();
  await page
    .getByLabel("Squad candidates")
    .getByRole("button", { name: "View Player 2 details" })
    .click();
  const selectionDialog = page.getByRole("dialog", {
    name: "Player 2",
  });
  await expect(selectionDialog.getByText("SELECTION DOSSIER")).toBeVisible();
  await expect(
    selectionDialog.getByRole("heading", { name: "Player 2" }),
  ).toBeVisible();
  await expect(selectionDialog.getByText("SKILL BREAKDOWN")).toBeVisible();
  await expect(
    selectionDialog.getByRole("button", {
      name: "Close Player 2 player details",
    }),
  ).toBeVisible();
  await selectionDialog
    .getByRole("button", { name: "Close Player 2 player details" })
    .click();
  await page
    .getByLabel("Five substitute slots")
    .getByRole("button")
    .first()
    .click();
  const playerFourteenButton = page
    .getByLabel("Squad candidates")
    .getByRole("button", { name: /^(?:\+|XI|SUB) Player 14\b/ });
  await playerFourteenButton.click();
  await page
    .getByLabel("Five substitute slots")
    .getByRole("button", { name: /S5 TAP TO ASSIGN/ })
    .click();
  await page
    .getByLabel("Squad candidates")
    .getByRole("button", { name: "View Player 14 details" })
    .click();
  const benchDialog = page.getByRole("dialog", { name: "Player 14" });
  await expect(benchDialog.getByText("SELECTION DOSSIER")).toBeVisible();
  await benchDialog
    .getByRole("button", { name: "Close Player 14 player details" })
    .click();
  await expect(benchDialog).not.toBeVisible();
  await expect(page.getByLabel("Five substitute slots")).toContainText(
    "Player 14",
  );
  await page.getByRole("button", { name: "PLAY MATCH" }).click();
  await expect(page.getByText("THE TEAMS ARE IN")).not.toBeVisible();
  await page
    .getByRole("button", { name: "NEXT >> LINE UPS >>" })
    .evaluate((button) => {
      button.click();
      button.click();
    });
  await expect(
    page.getByRole("heading", { name: "Confirmed teamsheets" }),
  ).toBeVisible();
  await expect(
    page
      .getByRole("heading", { name: "My Club", exact: true })
      .locator(".club-division-premier-league"),
  ).toHaveText("My Club");
  await expect(
    page
      .getByRole("heading", { name: "Albion", exact: true })
      .locator(".club-division-premier-league"),
  ).toHaveText("Albion");
  expect(matchRequests()).toBe(1);
  await page.getByRole("button", { name: "START MATCH ▶" }).click();
  await expect(
    page.getByRole("region", { name: "Full match player" }),
  ).toBeVisible();
  await expect(page.getByLabel(/Pitch view/)).toBeVisible();
  await expect(page.getByLabel("Albion 1, GK")).toBeVisible();
  await page.getByRole("button", { name: "TACTICS", exact: true }).click();
  const tacticsPanel = page.getByLabel("Match paused");
  await expect(tacticsPanel).toContainText("TACTICS");
  await tacticsPanel
    .getByLabel("Live formation", { exact: true })
    .selectOption("4-3-3");
  await tacticsPanel
    .getByLabel("Live possession instruction")
    .selectOption("pass-quickly");
  await tacticsPanel
    .getByLabel("Left wing player", { exact: true })
    .selectOption({ index: 10 });
  await tacticsPanel
    .getByRole("button", { name: "APPLY CHANGES & RETURN TO MATCH" })
    .click();
  await expect(tacticsPanel).not.toBeVisible();
  await expect(page.getByText("Formation: 4-3-3")).toBeVisible();
  await expect(page.getByText(/Pass Quickly/)).toBeVisible();
  await page.getByRole("button", { name: "TEAM / SUBS", exact: true }).click();
  await expect(page.getByLabel("Match paused")).toContainText("SUBSTITUTIONS");
  await page.getByLabel("PLAYER OFF").selectOption({ index: 1 });
  await page.getByLabel("PLAYER ON").selectOption({ index: 1 });
  await page.getByRole("button", { name: "CONFIRM SUBSTITUTION" }).click();
  await expect(page.getByText(/ ON · .* OFF/)).toBeVisible();
  await page.getByRole("button", { name: /RETURN TO MATCH/ }).click();
  await expect(page.getByLabel(/Pitch view/)).toBeVisible();
  const playback = page.locator(".playback-controls").getByRole("button");
  await expect(playback).toHaveText([/PLAY|PAUSE/, "2×", "3×", "MAX SPEED"]);
  await page.getByRole("button", { name: "MAX SPEED" }).click();
  const next = page.locator("#next-required-step-button-top");
  const summary = page.getByRole("region", { name: "Full time summary" });
  await expect(summary).toBeVisible();
  await expect(next).toContainText("MANAGER OFFICE");
  await expect(
    page.getByRole("heading", { name: "Match summary" }),
  ).toBeHidden();
  await summary
    .getByText("Match statistics and player ratings", { exact: true })
    .click();
  await expect(
    summary.getByRole("heading", { name: "Match summary" }),
  ).toBeVisible();
  await next.click();
  const clubDecisions = page.getByRole("region", { name: "Club decisions" });
  await expect(clubDecisions).toBeVisible();
  await expect(next).toBeDisabled();
  await clubDecisions.getByRole("button", { name: "RENEW NOW" }).click();
  await clubDecisions
    .getByRole("button", { name: "MAKE CONTRACT OFFER" })
    .click();
  await page.getByRole("button", { name: "Close offer response" }).click();
  await expect(next).toBeEnabled();
  await next.click();
  await expect(
    page.getByRole("heading", { name: "Manager's office" }),
  ).toBeVisible();
  await page.getByRole("button", { name: "8 Report" }).click();
  await expect(
    page.getByRole("heading", { name: "Match summary" }),
  ).toBeVisible();
  await expect(page.locator("body")).not.toContainText("club_key");
  expect(pageErrors).toEqual([]);
});

test("Instant Result has one compact summary with optional reports and one accounts action", async ({
  page,
}) => {
  const { matchRequests, accountRequests, pageErrors } = await mockCareer(
    page,
    false,
    [],
    false,
  );
  await page.emulateMedia({ colorScheme: "light" });
  await page.goto("./");
  await page.getByRole("button", { name: "LOAD", exact: true }).click();
  await expect(
    page.getByRole("heading", { name: "Manager's office" }),
  ).toBeVisible();
  await page.getByRole("button", { name: "3 Pick team" }).click();
  await page.getByLabel("RESULT TYPE").selectOption("instant");
  await page.getByRole("button", { name: "PLAY MATCH", exact: true }).click();
  await page.getByRole("button", { name: "NEXT >> MATCH >>" }).click();
  const summary = page.getByRole("region", { name: "Instant result summary" });
  await expect(summary.locator(".newspaper")).toBeVisible();
  await expect(
    summary.getByRole("heading", { name: "My Club 1–0 Albion" }),
  ).toBeVisible();
  await expect(
    page.getByRole("region", { name: "Match summary" }),
  ).toBeHidden();
  const next = page.locator("#next-required-step-button-top");
  await expect(next).toContainText("MANAGER OFFICE");
  await expect(next).not.toContainText("AUTO");
  await summary
    .getByText("Match statistics and player ratings", { exact: true })
    .click();
  const matchHeading = summary.getByRole("heading", {
    name: "Match summary",
    exact: true,
  });
  await expect(matchHeading).toHaveCSS("color", "rgb(255, 209, 92)");
  await page.emulateMedia({ colorScheme: "dark" });
  await expect(matchHeading).toHaveCSS("color", "rgb(255, 209, 92)");
  await expect(summary.locator(".newspaper h2").first()).toHaveCSS(
    "color",
    "rgb(23, 19, 13)",
  );

  await expect(
    page.getByRole("region", { name: "Match summary" }),
  ).toContainText("8.0");
  await next.click();
  await expect(
    page.getByRole("heading", { name: "Manager's office" }),
  ).toBeVisible();
  expect(accountRequests()).toBe(1);
  await page.getByRole("button", { name: "8 Report" }).click();
  await expect(
    page.getByRole("region", { name: "Match summary" }),
  ).toContainText("8.0");
  expect(matchRequests()).toBe(1);
  expect(pageErrors).toEqual([]);
});

test("neutral Instant Result shows the score and skips the assistant report", async ({
  page,
}) => {
  const { matchRequests, accountRequests } = await mockCareer(page, true);
  await page.goto("./");
  await page.getByRole("button", { name: "LOAD" }).click();
  await expect(
    page.getByRole("heading", { name: "Manager's office" }),
  ).toBeVisible();
  await page.keyboard.press("3");
  await page.getByLabel("RESULT TYPE").selectOption("instant");
  const next = page.locator("#next-required-step-button-top");
  await next.click();
  await page.getByRole("button", { name: "NEXT >> MATCH >>" }).click();
  await expect(
    page.getByRole("heading", { name: "City 1–0 Albion", exact: true }),
  ).toBeVisible();
  await expect(next).toContainText("MANAGER OFFICE");
  await next.click();
  await expect(
    page.getByRole("heading", { name: "Manager's office" }),
  ).toBeVisible();
  await page.getByRole("button", { name: "8 Report" }).click();
  await expect(page.getByText("NO ASSISTANT REPORT YET")).toBeVisible();
  expect(matchRequests()).toBe(1);
  expect(accountRequests()).toBe(1);
});

test("neutral replay clears when the manager continues", async ({ page }) => {
  await mockCareer(page, true);
  await page.goto("./");
  await page.getByRole("button", { name: "LOAD" }).click();
  const next = page.locator("#next-required-step-button-top");
  await next.click();
  await page.getByRole("button", { name: "CONTINUE → SIMULATE GAME" }).click();
  const replay = page.getByRole("button", {
    name: /WATCH LAST NEUTRAL REPLAY/,
  });
  await expect(replay).toBeVisible();
  await next.click();
  await expect(replay).toBeHidden();
  expect(
    await page.evaluate(() =>
      sessionStorage.getItem("gaffer-neutral-replay-1"),
    ),
  ).toBeNull();
});

test("historical squad opens without menus and returns to its season", async ({
  page,
}) => {
  await mockCareer(page);
  await page.goto("./");
  await page.getByRole("button", { name: "LOAD" }).click();
  await expect(
    page.getByRole("heading", { name: "Manager's office" }),
  ).toBeVisible();
  await page.getByRole("button", { name: "Career", exact: true }).click();
  await page.getByRole("button", { name: "MANAGER", exact: true }).click();
  await page.getByRole("button", { name: "View season 1 squad" }).click();
  await expect(
    page.getByRole("heading", { name: "Former Club squad" }),
  ).toBeVisible();
  await expect(
    page.getByRole("navigation", { name: "Career sections" }),
  ).toBeHidden();
  const player = page.getByRole("row", { name: /Retired Forward/ });
  await expect(player.getByRole("cell")).toHaveText([
    "Striker",
    "38",
    "Good",
    "12",
    "2",
    "5",
    "3",
    "7.2",
  ]);
  await page.getByRole("button", { name: "Return to season" }).click();
  await expect(
    page.getByRole("table", { name: "Manager season history" }),
  ).toBeVisible();
});

test("summer training labels advance through all five weeks without spending load credits", async ({
  page,
}) => {
  const { matchRequests } = await mockCareer(
    page,
    false,
    [],
    false,
    false,
    false,
    false,
    false,
    true,
    false,
    true,
  );
  let loads = 0;
  let trainingRequests = 0;
  page.on("request", (request) => {
    if (request.url().endsWith("/loads")) loads++;
    if (request.url().endsWith("/living-career/commands")) trainingRequests++;
  });
  const trainingSave = holdSaveResponse();
  await page.route(
    "**/living-career/commands",
    async (route) => {
      await trainingSave.wait;
      await route.fallback();
    },
    { times: 1 },
  );
  await page.setViewportSize({ width: 390, height: 844 });
  await page.goto("./");
  await page.getByRole("button", { name: "LOAD", exact: true }).click();
  const top = page.locator("#next-required-step-button-top");
  const bottom = page.locator("#next-required-step-button-bottom");
  await expect(top).toContainText("SUMMER PRESEASON TRAINING WEEK 1");
  await expect(bottom).toContainText("SUMMER PRESEASON TRAINING WEEK 1");
  await page.getByRole("button", { name: "3 Pick team" }).click();
  await expect(
    page.getByRole("button", { name: "PLAY MATCH", exact: true }),
  ).toBeDisabled();
  await bottom.click();
  await expect(top).toHaveText("SAVING · SUMMER PRESEASON TRAINING WEEK 1…");
  await expect(top).toBeDisabled();
  await expect(bottom).toBeDisabled();
  trainingSave.release();
  for (let week = 2; week <= 5; week++) {
    await expect(top).toContainText(
      `CONTINUE · SUMMER PRESEASON TRAINING WEEK ${week}`,
    );
    await top.click();
  }
  await expect(page.locator(".status-line")).toContainText(
    "prepare for friendly fixture 1",
  );
  await expect(top).toContainText("PLAY NEXT MATCH");
  expect(trainingRequests).toBe(5);
  expect(loads).toBe(1);
  expect(matchRequests()).toBe(0);
});

test("transfer cards and shortlist fit a phone and support comparing saved players", async ({
  page,
}) => {
  await mockCareer(page);
  await page.setViewportSize({ width: 320, height: 760 });
  await page.goto("./");
  await page.getByRole("button", { name: "LOAD", exact: true }).click();
  await page.getByRole("button", { name: "9 Market", exact: true }).click();
  const tabs = page.getByRole("navigation", {
    name: "Transfer market sections",
  });
  const title = await page
    .getByRole("heading", { name: "Transfer market & contracts" })
    .boundingBox();
  expect(title!.x + title!.width).toBeLessThanOrEqual(320);
  const spending = page.getByRole("region", { name: "Spending power" });
  await expect(spending.getByRole("term")).toHaveText([
    "Available spending",
    "Cash balance",
    "Transfer budget",
    "Reserved bids",
  ]);
  const balances = spending.locator("dl > div");
  expect(
    await balances.evaluateAll((rows) =>
      rows.every(
        (row, index) =>
          row.scrollWidth <= row.clientWidth &&
          row.getBoundingClientRect().right <= 320 &&
          (index === 0 ||
            row.getBoundingClientRect().top >=
              rows[index - 1].getBoundingClientRect().bottom),
      ),
    ),
  ).toBe(true);
  const listed = page.getByRole("article").filter({ hasText: "Aidan Kelly" });
  await expect(
    listed.getByRole("heading", { name: "Aidan Kelly" }),
  ).toBeVisible();
  const bid = listed.getByRole("slider", { name: "Bid (£ millions)" });
  await expect(bid).toHaveValue("2.4");
  await listed
    .getByRole("button", { name: /Increase bid for Aidan Kelly/ })
    .click();
  await expect(bid).toHaveValue("2.5");
  await listed
    .getByRole("button", { name: /Reduce bid for Aidan Kelly/ })
    .click();
  await expect(bid).toHaveValue("2.4");
  const saveListed = listed.getByRole("button", {
    name: "Shortlist Aidan Kelly",
  });
  const shortlistSave = holdSaveResponse();
  await page.route(
    "**/economy/commands",
    async (route) => {
      if (route.request().postDataJSON()?.operation === "shortlist-player") {
        await shortlistSave.wait;
      }
      await route.fallback();
    },
    { times: 1 },
  );
  await saveListed.click();
  await expect(saveListed).toBeDisabled();
  await expect(saveListed).toContainText("Saving…");
  shortlistSave.release();
  await expect(saveListed).toHaveAttribute("aria-pressed", "true");

  await tabs.getByRole("button", { name: "FREE AGENTS", exact: true }).click();
  const agent = page
    .getByRole("article")
    .filter({ hasText: "Veteran Forward" });
  const saveAgent = agent.getByRole("button", {
    name: "Shortlist Veteran Forward",
  });
  await saveAgent.click();
  await expect(saveAgent).toHaveAttribute("aria-pressed", "true");
  await tabs.getByRole("button", { name: "SHORTLIST", exact: true }).click();
  const shortlist = page.getByRole("region", { name: "Transfer shortlist" });
  const cards = shortlist.getByRole("article");
  await expect(cards).toHaveCount(2);
  await expect(cards.nth(1)).toContainText("Over budget");
  await shortlist.getByLabel("Compare for role").selectOption("Goalkeeper");
  await expect(cards.first()).toContainText("Natural");
  await expect(cards.first()).toContainText("£2.6m");
  expect(
    await cards.evaluateAll((items) =>
      items.every(
        (item) =>
          item.clientWidth >= item.scrollWidth &&
          item.getBoundingClientRect().right <= 320,
      ),
    ),
  ).toBe(true);
  expect((await cards.first().boundingBox())?.y).toBeLessThan(
    (await cards.nth(1).boundingBox())!.y,
  );

  await page.setViewportSize({ width: 1280, height: 800 });
  expect(
    await balances.evaluateAll(
      (rows) =>
        new Set(rows.map((row) => row.getBoundingClientRect().top)).size,
    ),
  ).toBe(1);
  const [first, second] = await Promise.all([
    cards.first().boundingBox(),
    cards.nth(1).boundingBox(),
  ]);
  expect(first?.y).toBe(second?.y);
  expect(first?.x).toBeLessThan(second!.x);
  await shortlist
    .getByRole("button", { name: "Remove Aidan Kelly from shortlist" })
    .click();
  await expect(cards).toHaveCount(1);
});

test("free agent wages flag the budget and refusal feedback can be closed or times out", async ({
  page,
}) => {
  await mockCareer(page);
  await page.goto("./");
  await page.getByRole("button", { name: "LOAD" }).click();
  await expect(
    page.getByRole("heading", { name: "Manager's office" }),
  ).toBeVisible();
  await page.keyboard.press("9");
  await page.getByRole("button", { name: "FREE AGENTS", exact: true }).click();
  const agent = page
    .getByRole("article")
    .filter({ hasText: "Veteran Forward" });
  await expect(agent.getByText("OVER BUDGET")).toBeVisible();
  await page.clock.install();
  const talk = agent.getByRole("button", { name: "OPEN CONTRACT TALKS" });
  await talk.click();
  const response = page.getByRole("dialog", { name: "Contract response" });
  await expect(response).toContainText("This player will not sign for you.");
  await response.getByRole("button", { name: "Close offer response" }).click();
  await expect(response).toBeHidden();
  await talk.click();
  await expect(response).toContainText("Close · 3");
  await page.clock.runFor(1_000);
  await expect(response).toContainText("Close · 2");
  await page.clock.runFor(1_000);
  await expect(response).toContainText("Close · 1");
  await page.clock.runFor(1_000);
  await expect(response).toBeHidden();
});

test("the office groups retirement news and a direct application opens a Yes or No offer", async ({
  page,
}) => {
  await mockCareer(page, false, ["Alex Campbell", "Paul Gilchrist"]);
  await page.goto("./");
  await page.getByRole("button", { name: "LOAD" }).click();
  const retirement = page.getByRole("complementary", {
    name: "Retiring at the end of the season",
  });
  await expect(retirement.getByRole("listitem")).toHaveText([
    "Alex Campbell",
    "Paul Gilchrist",
  ]);
  await page.getByRole("button", { name: "7 Clubs" }).click();
  await page.getByRole("button", { name: /Albion/ }).click();
  await expect(page.getByText("Apply to manage Albion")).toBeVisible();
  const request = page.waitForRequest("**/living-career/commands");
  await page.getByRole("button", { name: "APPLY FOR ROLE" }).click();
  expect((await request).postDataJSON()).toMatchObject({
    operation: "apply-job",
    club_name: "Albion",
  });
  const offer = page.getByRole("dialog", { name: "Job offer · Albion" });
  await expect(offer).toContainText("Do you want to accept?");
  const no = page.waitForRequest(
    (request) =>
      request.url().endsWith("/living-career/commands") &&
      request.postDataJSON()?.operation === "respond-job-offer",
  );
  await offer.getByRole("button", { name: "No", exact: true }).click();
  expect((await no).postDataJSON()).toMatchObject({
    offer_id: "offer-test",
    accept: false,
  });
  await expect(offer).toBeHidden();
  await page.getByRole("button", { name: "APPLY FOR ROLE" }).click();
  await expect(offer).toBeVisible();
  const yes = page.waitForRequest(
    (request) =>
      request.url().endsWith("/living-career/commands") &&
      request.postDataJSON()?.operation === "respond-job-offer",
  );
  await offer.getByRole("button", { name: "Yes", exact: true }).click();
  expect((await yes).postDataJSON()).toMatchObject({
    offer_id: "offer-test",
    accept: true,
  });
  await expect(offer).toBeHidden();
});

test("both kickoff controls block an unavailable substitute and recover together", async ({
  page,
}) => {
  const { players, matchRequests } = await mockCareer(page, false, [], false);
  await page.goto("./");
  await page.getByRole("button", { name: "LOAD", exact: true }).click();
  await page.getByRole("button", { name: "3 Pick team", exact: true }).click();
  const top = page.locator("#next-required-step-button-top");
  const play = page.getByRole("button", { name: "PLAY MATCH", exact: true });
  await expect(play).toBeEnabled();
  const benchName = await page
    .getByRole("region", { name: "Five substitute slots" })
    .locator("button > span:not(.team-drag-handle)")
    .first()
    .textContent();
  const substitute = players.find((player) => player.name === benchName);
  expect(substitute).toBeDefined();
  substitute!.availability = "Injured";
  // A failed launch refreshes availability without submitting an invalid team.
  await play.click();
  await expect(play).toBeDisabled();
  await expect(top).toBeDisabled();
  expect(matchRequests()).toBe(0);
  await page
    .getByRole("button", { name: "ASSISTANT TEAM ADVICE", exact: true })
    .click();
  await expect(play).toBeEnabled();
  await expect(top).toBeEnabled();
});

test("season completion refreshes the club division before any preseason advance", async ({
  page,
}) => {
  await mockCareer(page, false, [], false, true);
  await page.goto("./");
  await page.getByRole("button", { name: "LOAD", exact: true }).click();
  await page.getByRole("button", { name: "3 Pick team", exact: true }).click();
  await page.getByLabel("RESULT TYPE").selectOption("instant");
  await page.getByRole("button", { name: "PLAY MATCH", exact: true }).click();
  await page
    .getByRole("button", { name: "NEXT >> MATCH >>", exact: true })
    .click();
  await expect(page.locator(".top-bar")).toContainText("Championship");
});

test("a simulated season-ending final refreshes the new season budget before the office opens", async ({
  page,
}) => {
  await mockCareer(page, true, [], false, true);
  await page.goto("./");
  await page.getByRole("button", { name: "LOAD", exact: true }).click();
  const next = page.locator("#next-required-step-button-top");
  await next.click();
  await page
    .getByRole("button", { name: "CONTINUE → SIMULATE GAME", exact: true })
    .click();
  await expect(page.locator(".top-bar")).toContainText("Championship");
  await expect(next).toContainText("SEASON 2");
  await next.click();
  // The launch uses current economy data, rather than the review's embedded figures.
  await expect(
    page.locator(".season-launch-newspaper .season-launch-budgets"),
  ).toContainText("£386k");
  await expect(
    page.locator(".season-launch-newspaper .season-launch-budgets"),
  ).toContainText("£50k");
});

test("an unavailable managed squad does not block a neutral final", async ({
  page,
}) => {
  const { players } = await mockCareer(page, true, [], false);
  for (const player of players) player.availability = "Injured";
  await page.goto("./");
  await page.getByRole("button", { name: "LOAD", exact: true }).click();
  await page.keyboard.press("3");
  await expect(page.locator("#next-required-step-button-top")).toBeEnabled();
});

test("a missing rollover summary restores the saved office without replaying the match or charging a load", async ({
  page,
}) => {
  const { matchRequests, accountRequests, pageErrors } = await mockCareer(
    page,
    true,
    [],
    false,
    true,
    true,
  );
  let loads = 0;
  page.on("request", (request) => {
    if (request.url().endsWith("/loads")) loads++;
  });
  await page.goto("./");
  await page.getByRole("button", { name: "LOAD", exact: true }).click();
  await expect(
    page.getByRole("heading", { name: "Manager's office" }),
  ).toBeVisible();
  await page.locator("#next-required-step-button-top").click();
  await page.getByRole("button", { name: "CONTINUE → SIMULATE GAME" }).click();
  await expect(
    page.getByRole("heading", { name: "Season summary unavailable" }),
  ).toBeVisible();
  await page
    .getByRole("button", { name: "RETURN TO SAVED MANAGER OFFICE" })
    .click();
  await expect(
    page.getByRole("heading", { name: "Manager's office" }),
  ).toBeVisible();
  await expect(page.getByRole("button", { name: "3 Pick team" })).toBeEnabled();
  expect(loads).toBe(1);
  expect(matchRequests()).toBe(1);
  expect(accountRequests()).toBe(0);
  expect(pageErrors).toEqual([]);
});

test("a season-ending neutral final replaces the preparation message with its saved result", async ({
  page,
}) => {
  const { matchRequests } = await mockCareer(page, true, [], false, true);
  await page.goto("./");
  await page.getByRole("button", { name: "LOAD", exact: true }).click();
  await expect(
    page.getByRole("heading", { name: "Manager's office" }),
  ).toBeVisible();
  await page.locator("#next-required-step-button-top").click();
  await page.getByRole("button", { name: "CONTINUE → SIMULATE GAME" }).click();
  await expect(page.locator(".status-line")).toHaveText(
    "Neutral fixture result saved · the season review is ready.",
  );
  await expect(
    page.getByText(/The board have given you extra time/),
  ).toHaveCount(0);
  expect(matchRequests()).toBe(1);
});

test("renewal sliders announce their units and agreed terms refresh the squad without reloading", async ({
  page,
}) => {
  const { pageErrors } = await mockCareer(page);
  await page.goto("./");
  await page.getByRole("button", { name: "LOAD", exact: true }).click();
  await expect(
    page.getByRole("heading", { name: "Manager's office" }),
  ).toBeVisible();
  await page.getByRole("button", { name: "9 Market" }).click();
  await page.getByRole("button", { name: "CONTRACTS", exact: true }).click();
  await page.getByRole("button", { name: "RENEW NOW" }).click();
  const dialog = page.getByRole("dialog", { name: "Paul Gilchrist" });
  const wage = dialog.getByRole("slider", { name: "Weekly wage", exact: true });
  await wage.fill("600000");
  await expect(wage).toHaveAttribute("aria-valuetext", "£6k per week");
  const length = dialog.getByRole("slider", {
    name: "Contract length",
    exact: true,
  });
  await length.fill("2");
  await expect(length).toHaveAttribute("aria-valuetext", "2 years, 104 games");
  const renewalSave = holdSaveResponse();
  await page.route(
    "**/economy/commands",
    async (route) => {
      await renewalSave.wait;
      await route.fallback();
    },
    { times: 1 },
  );
  await dialog.getByRole("button", { name: "MAKE CONTRACT OFFER" }).click();
  await expect(
    dialog.getByRole("button", { name: "SAVING CONTRACT OFFER…" }),
  ).toBeDisabled();
  renewalSave.release();
  await page.getByRole("button", { name: "Close offer response" }).click();
  await expect(
    page.getByRole("row", { name: /Paul Gilchrist.*104 games/ }),
  ).toBeVisible();
  await page.getByRole("button", { name: "2 Squad" }).click();
  await expect(
    page.getByRole("option", { name: /Player 2.*104 games remaining/ }),
  ).toBeVisible();
  expect(pageErrors).toEqual([]);
});

test("a match 503 requires a free saved-state refresh before another match submission", async ({
  page,
}) => {
  const { matchRequests, pageErrors } = await mockCareer(
    page,
    true,
    [],
    false,
    false,
    false,
    true,
  );
  let loads = 0;
  page.on("request", (request) => {
    if (request.url().endsWith("/loads")) loads++;
  });
  await page.goto("./");
  await page.getByRole("button", { name: "LOAD", exact: true }).click();
  await expect(
    page.getByRole("heading", { name: "Manager's office" }),
  ).toBeVisible();
  await page.locator("#next-required-step-button-top").click();
  await page.getByRole("button", { name: "CONTINUE → SIMULATE GAME" }).click();
  const recovery = page
    .getByRole("alert")
    .filter({ hasText: "Check the saved career before continuing" });
  await expect(recovery).toContainText("Reference playtest-503");
  await page.getByRole("button", { name: "CONTINUE → SIMULATE GAME" }).click();
  expect(matchRequests()).toBe(1);
  await recovery.getByRole("button", { name: "REFRESH SAVED CAREER" }).click();
  await expect(
    page.getByRole("heading", { name: "Manager's office" }),
  ).toBeVisible();
  await expect(recovery).toBeHidden();
  expect(matchRequests()).toBe(1);
  expect(loads).toBe(1);
  expect(pageErrors).toEqual([]);
});

test("a committed renewal with a lost response is recovered without submitting it twice", async ({
  page,
}) => {
  const { accountRequests } = await mockCareer(
    page,
    false,
    [],
    true,
    false,
    false,
    false,
    true,
  );
  await page.goto("./");
  await page.getByRole("button", { name: "LOAD", exact: true }).click();
  await expect(
    page.getByRole("heading", { name: "Manager's office" }),
  ).toBeVisible();
  await page.getByRole("button", { name: "9 Market" }).click();
  await page.getByRole("button", { name: "CONTRACTS", exact: true }).click();
  await page.getByRole("button", { name: "RENEW NOW" }).click();
  await page.getByRole("button", { name: "MAKE CONTRACT OFFER" }).click();
  await page.getByRole("button", { name: "Close offer response" }).click();
  const recovery = page
    .getByRole("alert")
    .filter({ hasText: "Check the saved career before continuing" });
  await expect(recovery).toContainText("Reference renewal-503");
  await recovery.getByRole("button", { name: "REFRESH SAVED CAREER" }).click();
  await expect(
    page.getByRole("heading", { name: "Manager's office" }),
  ).toBeVisible();
  await page.getByRole("button", { name: "9 Market" }).click();
  await page.getByRole("button", { name: "CONTRACTS", exact: true }).click();
  await expect(
    page.getByRole("row", { name: /Paul Gilchrist.*156 games/ }),
  ).toBeVisible();
  expect(accountRequests()).toBe(1);
});

test("a rejected job application shows only the generic club response", async ({
  page,
}) => {
  await mockCareer(page, false, [], false, false, false, false, false, false);
  await page.goto("./");
  await page.getByRole("button", { name: "LOAD", exact: true }).click();
  await expect(
    page.getByRole("heading", { name: "Manager's office" }),
  ).toBeVisible();
  await page.getByRole("button", { name: "7 Clubs" }).click();
  await page.getByRole("button", { name: /Albion/ }).click();
  await page.getByRole("button", { name: "APPLY FOR ROLE" }).click();
  const response = page.getByRole("dialog", { name: "Job application" });
  await expect(response).toContainText("Albion are not interested.");
  await expect(
    page.getByRole("button", { name: "Yes", exact: true }),
  ).toHaveCount(0);
});

test("Club Decisions presents renewals and academy reviews together without accepting either automatically", async ({
  page,
}) => {
  const { accountRequests, pageErrors } = await mockCareer(
    page,
    false,
    [],
    true,
    false,
    false,
    false,
    false,
    true,
    true,
  );
  await page.goto("./");
  await page.getByRole("button", { name: "LOAD", exact: true }).click();
  const next = page.locator("#next-required-step-button-top");
  await expect(next).toContainText("REVIEW CLUB DECISIONS");
  await next.click();
  const decisions = page.getByRole("region", { name: "Club decisions" });
  await expect(decisions).toContainText(
    "1 expired contracts · 1 academy reviews",
  );
  await expect(
    decisions.getByRole("button", { name: "RENEW NOW" }),
  ).toBeVisible();
  await expect(
    decisions.getByRole("button", {
      name: "View Young Prospect trialist details",
    }),
  ).toBeVisible();
  expect(accountRequests()).toBe(0);
  await decisions
    .getByRole("button", { name: "View Young Prospect trialist details" })
    .click();
  await page.getByRole("button", { name: "CONTINUE TRIAL" }).click();
  await expect(decisions).toContainText(
    "1 expired contracts · 0 academy reviews",
  );
  await decisions.getByRole("button", { name: "RENEW NOW" }).click();
  await page.getByRole("button", { name: "MAKE CONTRACT OFFER" }).click();
  await page.getByRole("button", { name: "Close offer response" }).click();
  await expect(decisions).toContainText(
    "0 expired contracts · 0 academy reviews",
  );
  await expect(next).toContainText("PREPARE NEXT MATCH");
  expect(accountRequests()).toBe(1);
  expect(pageErrors).toEqual([]);
});

test("mobile selection works in either tap order and match controls stay visible while scrolling", async ({
  page,
}) => {
  const { pageErrors } = await mockCareer(page, false, [], false);
  await page.setViewportSize({ width: 390, height: 720 });
  await page.goto("./");
  await page.getByRole("button", { name: "LOAD", exact: true }).click();
  await expect(
    page.getByRole("heading", { name: "Manager's office" }),
  ).toBeVisible();
  await page.getByRole("button", { name: "3 Pick team" }).click();
  const guide = page.getByRole("region", { name: "Selection guide" });
  const candidates = page.getByLabel("Squad candidates");
  const leftCentre = page.locator('.pitch-board [data-slot-index="2"]');
  await leftCentre.click();
  await expect(guide).toContainText("Choose a player for Centre back");
  await candidates
    .getByRole("button", { name: /^(?:\+|XI|SUB) Player 4\b/ })
    .click();
  await expect(leftCentre).toHaveAttribute(
    "aria-label",
    /Centre back: Player 4/,
  );
  await candidates
    .getByRole("button", { name: /^(?:\+|XI|SUB) Player 3\b/ })
    .click();
  await expect(guide).toContainText("Place Player 3");
  const rightCentre = page.locator('.pitch-board [data-slot-index="3"]');
  await expect(rightCentre).toContainText("Natural fit");
  await rightCentre.click();
  await expect(rightCentre).toHaveAttribute(
    "aria-label",
    /Centre back: Player 3/,
  );
  await page.getByLabel("RESULT TYPE").selectOption("full");
  await page.clock.install();
  await page.getByRole("button", { name: "PLAY MATCH", exact: true }).click();
  await page.getByRole("button", { name: "NEXT >> LINE UPS >>" }).click();
  await page.getByRole("button", { name: "START MATCH ▶" }).click();
  const controls = page.getByRole("complementary", {
    name: "Mobile match controls",
  });
  for (const width of [390, 320]) {
    await page.setViewportSize({ width, height: 720 });
    await page.locator(".key-legend").scrollIntoViewIfNeeded();
    await expect(controls).toBeInViewport();
    await expect(controls.getByLabel("Mobile playback speed")).toBeInViewport();
    const bounds = await controls.boundingBox();
    expect(bounds!.x).toBeGreaterThanOrEqual(0);
    expect(bounds!.x + bounds!.width).toBeLessThanOrEqual(width);
  }
  await controls.getByRole("button", { name: "Pause match playback" }).click();
  await expect(
    controls.getByRole("button", { name: "Resume match playback" }),
  ).toBeVisible();
  expect(pageErrors).toEqual([]);
});
