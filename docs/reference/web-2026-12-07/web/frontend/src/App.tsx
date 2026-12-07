import { useEffect, useState } from "react";
import type { FormEvent } from "react";
import "./App.css";
import PlayerGame from "./PlayerGame";

type AdministrationOverview = {
  pending_registrations: number;
  active_users: number;
  audit_records: number;
};

type PendingRegistration = { id: number; email: string };
type ManagedCareer = {
  id: number;
  name: string;
  club_name: string;
  season: number;
  game_week: number;
  matches_played: number;
  last_played_at: string | null;
};
type ManagedUser = {
  id: number;
  name: string | null;
  email: string;
  role: string;
  account_state: string;
  credit_balance: number | null;
  unlimited_saves: boolean;
  saved_games: number;
  matches_played: number;
  careers: ManagedCareer[];
};
type ManagedUserMutation = Omit<
  ManagedUser,
  "saved_games" | "matches_played" | "careers"
> &
  Partial<Pick<ManagedUser, "saved_games" | "matches_played" | "careers">>;
type EngagementSummary = {
  summary: {
    saved_games: number;
    matches_played: number;
    players_with_saves: number;
  };
  top_users: {
    id: number;
    name: string | null;
    email: string;
    saved_games: number;
    matches_played: number;
  }[];
  top_careers: (ManagedCareer & {
    user_name: string | null;
    user_email: string;
  })[];
};
type GameDataClub = {
  source_team_id: number;
  source_name: string;
  name: string;
  division: string;
  country: string;
  default_formation: string;
  default_tactics: AdminTeamTactics;
  display_order: number;
};
type AdminTacticKey =
  | "positioning"
  | "possession"
  | "passing"
  | "aggression"
  | "defence"
  | "offside"
  | "marking";
type AdminTeamTactics = Record<AdminTacticKey, string>;
const adminTacticOptions: {
  key: AdminTacticKey;
  label: string;
  options: [string, string][];
}[] = [
  {
    key: "positioning",
    label: "Positioning",
    options: [
      ["push-forward", "Push Forward"],
      ["stay-back", "Stay Back"],
    ],
  },
  {
    key: "possession",
    label: "Possession",
    options: [
      ["keep-ball", "Keep the Ball"],
      ["pass-quickly", "Pass Quickly"],
    ],
  },
  {
    key: "passing",
    label: "Passing",
    options: [
      ["long-passes", "Long Passes"],
      ["short-passes", "Short Passes"],
    ],
  },
  {
    key: "aggression",
    label: "Aggression",
    options: [
      ["go-in-hard", "Go In Hard"],
      ["avoid-injury", "Avoid Injury"],
    ],
  },
  {
    key: "defence",
    label: "Defence",
    options: [
      ["full-pitch", "Full Pitch"],
      ["half-pitch", "Half Pitch"],
    ],
  },
  {
    key: "offside",
    label: "Offside",
    options: [
      ["offside-trap", "Offside Trap"],
      ["play-safe", "Play Safe"],
    ],
  },
  {
    key: "marking",
    label: "Marking",
    options: [
      ["man-to-man", "Man to Man"],
      ["zonal", "Zonal"],
    ],
  },
];
type GameDataPlayer = {
  source_player_id: number;
  name: string;
  age: number;
  country: string;
  current_level: PlayerLevel;
  potential_level: PlayerLevel;
};
type GameDataClubDetail = GameDataClub & { players: GameDataPlayer[] };

const playerLevels = [
  "Not bad",
  "Good",
  "Very good",
  "Excellent",
  "Superb",
  "Supremo",
  "Ace",
] as const;
type PlayerLevel = (typeof playerLevels)[number];

const adminFormations = [
  "4-4-2-standard",
  "4-4-2-diamond",
  "4-4-2-wingers",
  "4-4-2-cf",
  "4-4-2-dm",
  "4-4-2-am",
  "4-2-3-1",
  "4-2-3-1-cf",
  "4-3-2-1",
  "4-3-2-1-cf",
  "4-3-3",
  "3-4-3-standard",
  "3-4-3-diamond",
  "3-5-2",
  "3-5-2-cf",
  "4-5-1",
  "5-3-2",
  "5-4-1",
] as const;
type Career = {
  id: number;
  name: string;
  club_name: string;
  season: number;
  game_week: number;
  version: number;
  last_saved_at: string | null;
  recovery_status: string;
  manual_saves: { name: string; saved_at: string | null }[];
};
type Credits = { balance: number; unlimited: boolean };
type FootballView = {
  club: {
    name: string;
    division: string;
    reputation: string;
    stadium_capacity: number;
  };
  squad: {
    club_name: string;
    players: {
      name: string;
      position: string;
      proficiency: string;
      skill: string;
      age: number;
    }[];
  };
  divisions: {
    name: string;
    table: { club_name: string; played: number; points: number }[];
  }[];
  fixtures: {
    competition: string;
    round: number;
    home_club: string;
    away_club: string;
  }[];
  calendar: {
    calendar: {
      season: number;
      week: number;
      stage: string;
      friendly_opponents: string[];
    };
    competitions: string[];
  };
};

function csrfToken() {
  const cookie = document.cookie
    .split("; ")
    .find((value) => value.startsWith("XSRF-TOKEN="));
  return cookie ? decodeURIComponent(cookie.split("=").slice(1).join("=")) : "";
}

async function administrationRequest<T>(path: string, init?: RequestInit) {
  const response = await fetch(
    `${import.meta.env.BASE_URL}api/v1/admin${path}`,
    {
      credentials: "same-origin",
      ...init,
      headers: {
        Accept: "application/json",
        "Content-Type": "application/json",
        "X-XSRF-TOKEN": csrfToken(),
        ...init?.headers,
      },
    },
  );
  if (!response.ok) {
    const payload = (await response.json().catch(() => null)) as {
      error?: {
        message?: string;
        details?: { fields?: Record<string, string[]> };
      };
    } | null;
    const fieldMessage = Object.values(
      payload?.error?.details?.fields ?? {},
    ).flat()[0];
    throw new Error(
      fieldMessage ??
        payload?.error?.message ??
        "Administration request failed",
    );
  }
  return (await response.json()) as { data: T };
}

async function playerRequest<T>(path: string, init?: RequestInit) {
  const response = await fetch(`${import.meta.env.BASE_URL}api/v1${path}`, {
    credentials: "same-origin",
    ...init,
    headers: {
      Accept: "application/json",
      "Content-Type": "application/json",
      "X-XSRF-TOKEN": csrfToken(),
      ...init?.headers,
    },
  });
  if (!response.ok) throw new Error(`${response.status}`);
  return (await response.json()) as { data: T };
}

export function CareerLibrary() {
  const [careers, setCareers] = useState<Career[]>([]);
  const [credits, setCredits] = useState<Credits | null>(null);
  const [status, setStatus] = useState("Loading save library...");
  const [name, setName] = useState("");
  const [football, setFootball] = useState<FootballView | null>(null);
  const [view, setView] = useState<
    "club" | "squad" | "table" | "fixtures" | "calendar"
  >("club");

  async function refresh() {
    try {
      const [careerResponse, creditResponse] = await Promise.all([
        playerRequest<{ careers: Career[] }>("/careers"),
        playerRequest<Credits>("/me/credits"),
      ]);
      setCareers(careerResponse.data.careers);
      setCredits(creditResponse.data);
      setStatus("");
    } catch (error) {
      setStatus(
        error instanceof Error && error.message === "401"
          ? "Sign in to see your saved games."
          : "The save library is temporarily unavailable.",
      );
    }
  }

  useEffect(() => {
    void Promise.all([
      playerRequest<{ careers: Career[] }>("/careers"),
      playerRequest<Credits>("/me/credits"),
    ])
      .then(([careerResponse, creditResponse]) => {
        setCareers(careerResponse.data.careers);
        setCredits(creditResponse.data);
        setStatus("");
      })
      .catch((error: unknown) => {
        setStatus(
          error instanceof Error && error.message === "401"
            ? "Sign in to see your saved games."
            : "The save library is temporarily unavailable.",
        );
      });
  }, []);

  async function createCareer(event: FormEvent) {
    event.preventDefault();
    try {
      await playerRequest("/careers", {
        method: "POST",
        body: JSON.stringify({ name, club_name: "My Club" }),
      });
      setName("");
      await refresh();
    } catch {
      setStatus("The new career could not be created. Please retry.");
    }
  }

  async function manualSave(career: Career) {
    const slotName = window.prompt("Name this manual save:");
    if (!slotName) return;
    try {
      await playerRequest(`/careers/${career.id}/manual-saves`, {
        method: "POST",
        body: JSON.stringify({
          slot_name: slotName,
          expected_version: career.version,
          idempotency_key: crypto.randomUUID(),
        }),
      });
      await refresh();
    } catch {
      setStatus("The manual save was not written. Check credits and retry.");
    }
  }

  async function openCareer(career: Career) {
    setStatus("Loading football world...");
    try {
      const [club, squad, divisions, fixtures, calendar] = await Promise.all([
        playerRequest<{ club: FootballView["club"] }>(
          `/careers/${career.id}/football/club`,
        ),
        playerRequest<FootballView["squad"]>(
          `/careers/${career.id}/football/squad`,
        ),
        playerRequest<{ divisions: FootballView["divisions"] }>(
          `/careers/${career.id}/football/divisions`,
        ),
        playerRequest<{ fixtures: FootballView["fixtures"] }>(
          `/careers/${career.id}/football/fixtures`,
        ),
        playerRequest<FootballView["calendar"]>(
          `/careers/${career.id}/football/calendar`,
        ),
      ]);
      setFootball({
        club: club.data.club,
        squad: squad.data,
        divisions: divisions.data.divisions,
        fixtures: fixtures.data.fixtures,
        calendar: calendar.data,
      });
      setView("club");
      setStatus("");
    } catch {
      setStatus("The football world could not be loaded.");
    }
  }

  return (
    <main className="save-library">
      <header className="library-header">
        <div>
          <p>THE GAFFER · SAVE ROOM</p>
          <h1>My Club</h1>
        </div>
        <div className="credit-display">
          <strong>
            {credits?.unlimited ? "∞" : (credits?.balance ?? "--")}
          </strong>
          <span>load credits</span>
        </div>
      </header>
      <section className="library-panel">
        <div className="library-title">
          <span>01</span>
          <h2>Career library</h2>
        </div>
        {status && <p role="status">{status}</p>}
        <div className="career-grid">
          {careers.map((career) => (
            <article key={career.id}>
              <p className="career-label">
                SEASON {career.season} · WEEK {career.game_week}
              </p>
              <h3>{career.name}</h3>
              <strong>{career.club_name}</strong>
              <p>
                {career.recovery_status === "healthy"
                  ? "Save verified"
                  : "Recovered from previous save"}
              </p>
              <small>{career.manual_saves.length}/5 named saves</small>
              <div className="career-actions">
                <button onClick={() => void openCareer(career)}>
                  Open career
                </button>
                <button onClick={() => void manualSave(career)}>
                  Manual save
                </button>
              </div>
            </article>
          ))}
        </div>
      </section>
      {football && (
        <section className="library-panel football-browser">
          <div className="library-title">
            <span>02</span>
            <h2>{football.club.name}</h2>
          </div>
          <nav className="football-tabs" aria-label="Football sections">
            {(["club", "squad", "table", "fixtures", "calendar"] as const).map(
              (tab) => (
                <button
                  key={tab}
                  aria-current={view === tab ? "page" : undefined}
                  onClick={() => setView(tab)}
                >
                  {tab}
                </button>
              ),
            )}
          </nav>
          {view === "club" && (
            <div className="club-summary">
              <strong>{football.club.name}</strong>
              <span>{football.club.division}</span>
              <span>{football.club.reputation} reputation</span>
              <span>
                {football.club.stadium_capacity.toLocaleString()} capacity
              </span>
            </div>
          )}
          {view === "squad" && (
            <div className="data-table">
              <div className="data-row heading">
                <span>Player</span>
                <span>Position</span>
                <span>Skill</span>
                <span>Age</span>
              </div>
              {football.squad.players.map((player) => (
                <div className="data-row" key={player.name}>
                  <span>{player.name}</span>
                  <span>
                    {player.position} · {player.proficiency}
                  </span>
                  <span>{player.skill}</span>
                  <span>{player.age}</span>
                </div>
              ))}
            </div>
          )}
          {view === "table" && (
            <div className="data-table">
              <h3>{football.divisions[0].name}</h3>
              {football.divisions[0].table.map((row, index) => (
                <div className="data-row table-row" key={row.club_name}>
                  <span>
                    {index + 1}. {row.club_name}
                  </span>
                  <span>{row.played}</span>
                  <span>{row.points} pts</span>
                </div>
              ))}
            </div>
          )}
          {view === "fixtures" && (
            <div className="fixture-list">
              {football.fixtures.slice(0, 40).map((fixture, index) => (
                <div key={`${fixture.competition}-${fixture.round}-${index}`}>
                  <small>
                    {fixture.competition} · R{fixture.round}
                  </small>
                  <span>
                    {fixture.home_club} v {fixture.away_club}
                  </span>
                </div>
              ))}
            </div>
          )}
          {view === "calendar" && (
            <div className="club-summary">
              <strong>
                Season {football.calendar.calendar.season}, week{" "}
                {football.calendar.calendar.week}
              </strong>
              <span>{football.calendar.calendar.stage}</span>
              <span>
                Friendlies:{" "}
                {football.calendar.calendar.friendly_opponents.join(", ")}
              </span>
              <span>{football.calendar.competitions.join(" · ")}</span>
            </div>
          )}
        </section>
      )}
      <section className="library-panel">
        <div className="library-title">
          <span>03</span>
          <h2>New career</h2>
        </div>
        <form
          className="career-create"
          onSubmit={(event) => void createCareer(event)}
        >
          <label>
            Career name
            <input
              required
              maxLength={80}
              value={name}
              onChange={(event) => setName(event.target.value)}
            />
          </label>
          <label>
            Club
            <input value="My Club" readOnly />
          </label>
          <button type="submit">Start game</button>
        </form>
      </section>
    </main>
  );
}

function AdministrationShell() {
  const [overview, setOverview] = useState<AdministrationOverview | null>(null);
  const [engagement, setEngagement] = useState<EngagementSummary | null>(null);
  const [registrations, setRegistrations] = useState<PendingRegistration[]>([]);
  const [users, setUsers] = useState<ManagedUser[]>([]);
  const [usersLoaded, setUsersLoaded] = useState(false);
  const [userLoadError, setUserLoadError] = useState("");
  const [failed, setFailed] = useState(false);
  const [message, setMessage] = useState("");
  const [inviteEmail, setInviteEmail] = useState("");
  const [inviteMode, setInviteMode] = useState("approval_queue");
  const [selectedUser, setSelectedUser] = useState<ManagedUser | null>(null);
  const [clubs, setClubs] = useState<GameDataClub[]>([]);
  const [countries, setCountries] = useState<string[]>([]);
  const [clubQuery, setClubQuery] = useState("");
  const [selectedClub, setSelectedClub] = useState<GameDataClubDetail | null>(
    null,
  );
  const [selectedPlayer, setSelectedPlayer] = useState<GameDataPlayer | null>(
    null,
  );
  const [swapClubId, setSwapClubId] = useState("");

  useEffect(() => {
    void Promise.all([
      administrationRequest<AdministrationOverview>("/overview"),
      administrationRequest<EngagementSummary>("/engagement"),
      administrationRequest<{ registrations: PendingRegistration[] }>(
        "/registrations",
      ),
      administrationRequest<{ clubs: GameDataClub[]; countries: string[] }>(
        "/game-data/clubs",
      ),
    ])
      .then(
        ([
          overviewResponse,
          engagementResponse,
          registrationResponse,
          clubResponse,
        ]) => {
          setOverview(overviewResponse.data);
          setEngagement(engagementResponse.data);
          setRegistrations(registrationResponse.data.registrations);
          setClubs(clubResponse.data.clubs);
          setCountries(clubResponse.data.countries);
        },
      )
      .catch(() => setFailed(true));

    void administrationRequest<{ users: ManagedUser[] }>("/users")
      .then((response) => {
        setUsers(response.data.users);
        setUserLoadError("");
      })
      .catch((error: unknown) => {
        setUserLoadError(
          error instanceof Error
            ? error.message
            : "Registered users could not be loaded.",
        );
      })
      .finally(() => setUsersLoaded(true));
  }, []);

  async function decideRegistration(
    registration: PendingRegistration,
    decision: "approve" | "reject",
  ) {
    const reason = window.prompt(
      `Reason to ${decision} ${registration.email}:`,
    );
    if (!reason) return;
    await administrationRequest(
      `/registrations/${registration.id}/${decision}`,
      {
        method: "POST",
        body: JSON.stringify({ reason, confirmed: true }),
      },
    );
    setRegistrations((current) =>
      current.filter(({ id }) => id !== registration.id),
    );
    setOverview(
      (current) =>
        current && {
          ...current,
          pending_registrations: Math.max(0, current.pending_registrations - 1),
          active_users: current.active_users + (decision === "approve" ? 1 : 0),
        },
    );
    setMessage(
      `${registration.email} ${decision === "approve" ? "approved" : "rejected"}.`,
    );
  }

  async function inviteUser(event: FormEvent) {
    event.preventDefault();
    const reason = window.prompt(`Reason to invite ${inviteEmail}:`);
    if (!reason) return;
    await administrationRequest("/invitations", {
      method: "POST",
      body: JSON.stringify({
        email: inviteEmail,
        approval_mode: inviteMode,
        reason,
        confirmed: true,
      }),
    });
    setMessage(`Invitation prepared for ${inviteEmail}.`);
    setInviteEmail("");
  }

  async function searchUsers(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const query =
      new FormData(event.currentTarget).get("email")?.toString() ?? "";
    setUsersLoaded(false);
    setUserLoadError("");
    try {
      const response = await administrationRequest<{ users: ManagedUser[] }>(
        `/users?email=${encodeURIComponent(query)}`,
      );
      setUsers(response.data.users);
    } catch (error) {
      setUserLoadError(
        error instanceof Error
          ? error.message
          : "Registered users could not be loaded.",
      );
    } finally {
      setUsersLoaded(true);
    }
  }

  async function saveUser(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const form = event.currentTarget;
    const data = new FormData(form);
    const email = data.get("email")?.toString() ?? "";
    const reason = data.get("reason")?.toString() ?? "";
    try {
      const response = await administrationRequest<{
        user: ManagedUserMutation;
      }>(selectedUser ? `/users/${selectedUser.id}` : "/users", {
        method: selectedUser ? "PUT" : "POST",
        body: JSON.stringify({
          name: data.get("name"),
          email,
          password: data.get("password"),
          password_confirmation: data.get("password_confirmation"),
          reason,
          confirmed: true,
        }),
      });
      const savedUser: ManagedUser = {
        ...response.data.user,
        saved_games:
          response.data.user.saved_games ?? selectedUser?.saved_games ?? 0,
        matches_played:
          response.data.user.matches_played ??
          selectedUser?.matches_played ??
          0,
        careers: response.data.user.careers ?? selectedUser?.careers ?? [],
      };
      setUsers((current) => {
        const exists = current.some(({ id }) => id === savedUser.id);
        return exists
          ? current.map((user) => (user.id === savedUser.id ? savedUser : user))
          : [...current, savedUser].sort((left, right) =>
              left.email.localeCompare(right.email),
            );
      });
      setMessage(
        selectedUser
          ? `${savedUser.email} updated. Any new password is active now.`
          : `${savedUser.email} created with 50 load game credits.`,
      );
      setSelectedUser(null);
      form.reset();
    } catch (error) {
      setMessage(
        error instanceof Error ? error.message : "The user could not be saved.",
      );
    }
  }

  async function changeUserState(
    user: ManagedUser,
    action: "suspend" | "reactivate" | "password-reset",
  ) {
    const reason = window.prompt(`Reason for ${action} on ${user.email}:`);
    if (!reason) return;
    await administrationRequest(`/users/${user.id}/${action}`, {
      method: "POST",
      body: JSON.stringify({ reason, confirmed: true }),
    });
    setMessage(`${action} completed for ${user.email}.`);
    setUsers((current) =>
      current.map((item) =>
        item.id === user.id && action !== "password-reset"
          ? {
              ...item,
              account_state: action === "suspend" ? "suspended" : "active",
            }
          : item,
      ),
    );
  }

  async function adjustCredits(user: ManagedUser) {
    const amount = Number(
      window.prompt(`Credit adjustment for ${user.email}:`, "10"),
    );
    if (!Number.isInteger(amount) || amount === 0) return;
    const reason = window.prompt("Reason for this adjustment:");
    if (!reason) return;
    const response = await administrationRequest<{ balance: number }>(
      `/users/${user.id}/credits`,
      {
        method: "POST",
        body: JSON.stringify({ amount, reason, confirmed: true }),
      },
    );
    setUsers((current) =>
      current.map((item) =>
        item.id === user.id
          ? { ...item, credit_balance: response.data.balance }
          : item,
      ),
    );
    setMessage(`Credit balance updated for ${user.email}.`);
  }

  async function showCreditHistory(user: ManagedUser) {
    const response = await administrationRequest<{
      history: { entry_type: string; amount: number; reason: string }[];
    }>(`/users/${user.id}/credits`);
    const lines = response.data.history
      .slice(0, 10)
      .map(
        (entry) =>
          `${entry.amount > 0 ? "+" : ""}${entry.amount} · ${entry.entry_type} · ${entry.reason}`,
      );
    window.alert(lines.length ? lines.join("\n") : "No credit entries.");
  }

  async function openClub(club: GameDataClub) {
    try {
      const response = await administrationRequest<{
        club: GameDataClubDetail;
      }>(`/game-data/clubs/${club.source_team_id}`);
      setSelectedClub(response.data.club);
      setSelectedPlayer(null);
      setSwapClubId("");
    } catch (error) {
      setMessage(
        error instanceof Error
          ? error.message
          : "The club could not be loaded.",
      );
    }
  }

  async function saveClub(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!selectedClub) return;
    const data = new FormData(event.currentTarget);
    try {
      const response = await administrationRequest<{
        club: GameDataClubDetail;
      }>(`/game-data/clubs/${selectedClub.source_team_id}`, {
        method: "PUT",
        body: JSON.stringify({
          name: data.get("name"),
          default_formation: data.get("default_formation"),
          default_tactics: Object.fromEntries(
            adminTacticOptions.map(({ key }) => [
              key,
              data.get(`tactic:${key}`),
            ]),
          ),
          reason: data.get("reason"),
          confirmed: true,
        }),
      });
      setClubs((current) =>
        current.map((club) =>
          club.source_team_id === response.data.club.source_team_id
            ? response.data.club
            : club,
        ),
      );
      setSelectedClub(null);
      setSelectedPlayer(null);
      setMessage(`${response.data.club.name} saved for new careers.`);
    } catch (error) {
      setMessage(
        error instanceof Error ? error.message : "The club could not be saved.",
      );
    }
  }

  async function savePlayer(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!selectedPlayer || !selectedClub) return;
    const data = new FormData(event.currentTarget);
    try {
      const response = await administrationRequest<{ player: GameDataPlayer }>(
        `/game-data/players/${selectedPlayer.source_player_id}`,
        {
          method: "PUT",
          body: JSON.stringify({
            name: data.get("name"),
            age: Number(data.get("age")),
            country: data.get("country"),
            current_level: data.get("current_level"),
            potential_level: data.get("potential_level"),
            reason: data.get("reason"),
            confirmed: true,
          }),
        },
      );
      setSelectedClub(
        (current) =>
          current && {
            ...current,
            players: current.players.map((player) =>
              player.source_player_id === response.data.player.source_player_id
                ? response.data.player
                : player,
            ),
          },
      );
      setSelectedPlayer(null);
      setMessage(
        `${response.data.player.name} saved. Their skill profile was recalculated for new careers.`,
      );
    } catch (error) {
      setMessage(
        error instanceof Error
          ? error.message
          : "The player could not be saved.",
      );
    }
  }

  async function swapClubDivisions() {
    if (!selectedClub || !swapClubId) return;
    const otherClub = clubs.find(
      (club) => club.source_team_id === Number(swapClubId),
    );
    if (!otherClub) return;
    const recalculationChoice = window.prompt(
      `Swap ${selectedClub.name} (${selectedClub.division}) with ${otherClub.name} (${otherClub.division})?\n\nType YES to recalculate both squads, club strength and opening budgets to the reputation level of the club they replace.\n\nType NO to swap the clubs as-is, preserving their current players, reputation and budget level.`,
    );
    if (recalculationChoice === null) return;
    const normalizedChoice = recalculationChoice.trim().toLowerCase();
    if (normalizedChoice !== "yes" && normalizedChoice !== "no") {
      setMessage("Enter YES to recalculate or NO to swap the clubs as-is.");
      return;
    }
    const recalculate = normalizedChoice === "yes";
    const reason = window.prompt("Reason for this division swap:");
    if (!reason) return;
    try {
      const response = await administrationRequest<{
        clubs: GameDataClubDetail[];
        recalculated: boolean;
      }>("/game-data/division-swaps", {
        method: "POST",
        body: JSON.stringify({
          first_source_team_id: selectedClub.source_team_id,
          second_source_team_id: otherClub.source_team_id,
          recalculate,
          reason,
          confirmed: true,
        }),
      });
      const changed = response.data.clubs;
      setClubs((current) =>
        current.map(
          (club) =>
            changed.find(
              (candidate) => candidate.source_team_id === club.source_team_id,
            ) ?? club,
        ),
      );
      setSelectedClub(changed[0]);
      setSelectedPlayer(null);
      setSwapClubId("");
      setMessage(
        `${changed[0].name} and ${changed[1].name} swapped divisions ${response.data.recalculated ? "with recalculated squads, stature and budgets" : "as-is"}.`,
      );
    } catch (error) {
      setMessage(
        error instanceof Error
          ? error.message
          : "The division swap could not be completed.",
      );
    }
  }

  return (
    <main className="admin-terminal">
      <header className="admin-masthead">
        <div>
          <p className="admin-kicker">THE GAFFER CONTROL ROOM</p>
          <h1>Administration</h1>
        </div>
        <div className="admin-status" aria-label="System status">
          <span aria-hidden="true">●</span> SECURE SESSION
        </div>
      </header>

      <nav className="admin-nav" aria-label="Administration sections">
        <a href="#overview" aria-current="page">
          Overview
        </a>
        <a href="#engagement">Engagement</a>
        <a href="#registrations">Registrations</a>
        <a href="#users">Users</a>
        <a href="#game-data">Game data</a>
        <span>Audit log</span>
      </nav>

      <section
        id="overview"
        className="admin-panel"
        aria-labelledby="overview-title"
      >
        <div className="admin-panel-title">
          <span>01</span>
          <h2 id="overview-title">Manager's desk</h2>
        </div>
        {failed ? (
          <p role="alert" className="admin-alert">
            Unable to load the control-room summary.
          </p>
        ) : (
          <div className="admin-metrics" aria-busy={overview === null}>
            <article>
              <strong>{overview?.pending_registrations ?? "--"}</strong>
              <span>Awaiting approval</span>
            </article>
            <article>
              <strong>{overview?.active_users ?? "--"}</strong>
              <span>Active accounts</span>
            </article>
            <article>
              <strong>{overview?.audit_records ?? "--"}</strong>
              <span>Audit records</span>
            </article>
          </div>
        )}
      </section>

      <section
        id="engagement"
        className="admin-panel"
        aria-labelledby="engagement-title"
      >
        <div className="admin-panel-title">
          <span>02</span>
          <h2 id="engagement-title">Touchline leaderboard</h2>
        </div>
        <div className="admin-metrics" aria-busy={engagement === null}>
          <article>
            <strong>{engagement?.summary.saved_games ?? "--"}</strong>
            <span>Saved careers</span>
          </article>
          <article>
            <strong>{engagement?.summary.matches_played ?? "--"}</strong>
            <span>Matches played</span>
          </article>
          <article>
            <strong>{engagement?.summary.players_with_saves ?? "--"}</strong>
            <span>Managers engaged</span>
          </article>
        </div>
        {engagement && (
          <div className="admin-leaderboards">
            <section aria-labelledby="manager-leaderboard-title">
              <h3 id="manager-leaderboard-title">Most active managers</h3>
              {engagement.top_users.length === 0 ? (
                <p>No careers have kicked off yet.</p>
              ) : (
                <ol>
                  {engagement.top_users.map((user) => (
                    <li key={user.id}>
                      <span>
                        <strong>{user.name || user.email}</strong>
                        {user.name && <small>{user.email}</small>}
                      </span>
                      <b>{user.matches_played} matches</b>
                      <small>{user.saved_games} saves</small>
                    </li>
                  ))}
                </ol>
              )}
            </section>
            <section aria-labelledby="career-leaderboard-title">
              <h3 id="career-leaderboard-title">Longest careers</h3>
              {engagement.top_careers.length === 0 ? (
                <p>No saves to rank yet.</p>
              ) : (
                <ol>
                  {engagement.top_careers.map((career) => (
                    <li key={career.id}>
                      <span>
                        <strong>{career.name}</strong>
                        <small>
                          {career.club_name} ·{" "}
                          {career.user_name || career.user_email}
                        </small>
                      </span>
                      <b>{career.matches_played} matches</b>
                      <small>Season {career.season}</small>
                    </li>
                  ))}
                </ol>
              )}
            </section>
          </div>
        )}
      </section>

      {message && (
        <p className="admin-message" role="status">
          {message}
        </p>
      )}

      <section
        id="registrations"
        className="admin-panel"
        aria-labelledby="registration-title"
      >
        <div className="admin-panel-title">
          <span>03</span>
          <h2 id="registration-title">Approval queue</h2>
        </div>
        <div className="admin-list">
          {registrations.length === 0 ? (
            <p>No registrations await review.</p>
          ) : (
            registrations.map((registration) => (
              <article key={registration.id}>
                <span>{registration.email}</span>
                <div className="admin-actions">
                  <button
                    onClick={() =>
                      void decideRegistration(registration, "approve")
                    }
                  >
                    Approve + 50
                  </button>
                  <button
                    className="danger"
                    onClick={() =>
                      void decideRegistration(registration, "reject")
                    }
                  >
                    Reject
                  </button>
                </div>
              </article>
            ))
          )}
        </div>
      </section>

      <section className="admin-panel" aria-labelledby="invite-title">
        <div className="admin-panel-title">
          <span>04</span>
          <h2 id="invite-title">Invite player</h2>
        </div>
        <form
          className="admin-form"
          onSubmit={(event) => void inviteUser(event)}
        >
          <label>
            Email
            <input
              required
              type="email"
              value={inviteEmail}
              onChange={(event) => setInviteEmail(event.target.value)}
            />
          </label>
          <label>
            After acceptance
            <select
              value={inviteMode}
              onChange={(event) => setInviteMode(event.target.value)}
            >
              <option value="approval_queue">Send to approval queue</option>
              <option value="pre_approved">Activate immediately</option>
            </select>
          </label>
          <button type="submit">Send invitation</button>
        </form>
      </section>

      <section id="users" className="admin-panel" aria-labelledby="users-title">
        <div className="admin-panel-title">
          <span>05</span>
          <h2 id="users-title">User control</h2>
        </div>
        <form
          className="admin-form admin-search"
          onSubmit={(event) => void searchUsers(event)}
        >
          <label>
            Email search
            <input name="email" type="search" />
          </label>
          <button type="submit">Find users</button>
        </form>
        <form
          key={selectedUser?.id ?? "new-user"}
          className="admin-form admin-user-editor"
          onSubmit={(event) => void saveUser(event)}
        >
          <label>
            Display name
            <input
              name="name"
              defaultValue={selectedUser?.name ?? ""}
              maxLength={255}
            />
          </label>
          <label>
            Email address
            <input
              required
              name="email"
              type="email"
              defaultValue={selectedUser?.email ?? ""}
            />
          </label>
          <label>
            {selectedUser ? "New password (optional)" : "Password"}
            <input
              required={!selectedUser}
              name="password"
              type="password"
              autoComplete="new-password"
              minLength={12}
            />
          </label>
          <label>
            Confirm password
            <input
              required={!selectedUser}
              name="password_confirmation"
              type="password"
              autoComplete="new-password"
              minLength={12}
            />
          </label>
          <label>
            Administration reason
            <input
              required
              name="reason"
              minLength={3}
              maxLength={1000}
              placeholder="Why is this account being changed?"
            />
          </label>
          <div className="admin-editor-actions">
            <button type="submit">
              {selectedUser ? "Save user" : "Add user"}
            </button>
            {selectedUser && (
              <button type="button" onClick={() => setSelectedUser(null)}>
                Cancel edit
              </button>
            )}
          </div>
          <p>
            {selectedUser
              ? "Leave the password blank to keep the current password. Setting one signs the user out everywhere."
              : "New accounts are activated immediately with 50 load game credits."}
          </p>
        </form>
        <div className="admin-list">
          {!usersLoaded ? (
            <p>Loading registered users…</p>
          ) : userLoadError ? (
            <p role="alert" className="admin-alert">
              {userLoadError}
            </p>
          ) : users.length === 0 ? (
            <p>No registered users match this search.</p>
          ) : (
            users.map((user) => (
              <article key={user.id}>
                <div className="admin-user-identity">
                  {user.name && <strong>{user.name}</strong>}
                  {user.email}
                  <small>{user.account_state}</small>
                  <small>
                    {user.unlimited_saves
                      ? "unlimited career loads"
                      : `${user.credit_balance ?? "--"} load credits`}
                  </small>
                  <small>
                    {user.saved_games} saved{" "}
                    {user.saved_games === 1 ? "career" : "careers"} ·{" "}
                    {user.matches_played} matches
                  </small>
                  {user.careers.length > 0 && (
                    <details className="admin-user-careers">
                      <summary>View save engagement</summary>
                      <ul>
                        {user.careers.map((career) => (
                          <li key={career.id}>
                            <span>
                              <strong>{career.name}</strong>
                              <small>{career.club_name}</small>
                            </span>
                            <span>
                              Season {career.season} · Week {career.game_week}
                              <small>
                                {career.matches_played} matches played
                              </small>
                            </span>
                            <small>
                              {career.last_played_at
                                ? `Last played ${new Date(career.last_played_at).toLocaleDateString()}`
                                : "Not played yet"}
                            </small>
                          </li>
                        ))}
                      </ul>
                    </details>
                  )}
                </div>
                <div className="admin-actions">
                  <button onClick={() => setSelectedUser(user)}>
                    Edit user
                  </button>
                  <button onClick={() => void adjustCredits(user)}>
                    Adjust load credits
                  </button>
                  <button onClick={() => void showCreditHistory(user)}>
                    Load credit history
                  </button>
                  {user.role === "player" &&
                    user.account_state === "active" && (
                      <button
                        className="danger"
                        onClick={() => void changeUserState(user, "suspend")}
                      >
                        Suspend
                      </button>
                    )}
                  {user.role === "player" &&
                    user.account_state === "suspended" && (
                      <button
                        onClick={() => void changeUserState(user, "reactivate")}
                      >
                        Reactivate
                      </button>
                    )}
                  <button
                    onClick={() => void changeUserState(user, "password-reset")}
                  >
                    Reset link
                  </button>
                </div>
              </article>
            ))
          )}
        </div>
      </section>

      <section
        id="game-data"
        className="admin-panel"
        aria-labelledby="game-data-title"
      >
        <div className="admin-panel-title">
          <span>06</span>
          <h2 id="game-data-title">Club &amp; player data</h2>
        </div>
        <p className="admin-data-note">
          Changes apply when a new career is created. Existing saves keep their
          original data.
        </p>
        <div className="admin-data-layout">
          <aside className="admin-club-browser">
            <label>
              FIND CLUB
              <input
                type="search"
                value={clubQuery}
                onChange={(event) => setClubQuery(event.target.value)}
                placeholder="Name or division"
              />
            </label>
            <div className="admin-club-results">
              {clubs
                .filter((club) =>
                  `${club.name} ${club.division}`
                    .toLowerCase()
                    .includes(clubQuery.toLowerCase()),
                )
                .slice(0, 80)
                .map((club) => (
                  <button
                    type="button"
                    aria-pressed={
                      selectedClub?.source_team_id === club.source_team_id
                    }
                    key={club.source_team_id}
                    onClick={() => void openClub(club)}
                  >
                    <strong>{club.name}</strong>
                    <small>{club.division}</small>
                  </button>
                ))}
            </div>
          </aside>
          <div className="admin-data-editor">
            {selectedClub ? (
              <>
                <form
                  key={`${selectedClub.source_team_id}-${selectedClub.name}-${selectedClub.default_formation}`}
                  className="admin-form admin-club-editor"
                  onSubmit={(event) => void saveClub(event)}
                >
                  <label>
                    CLUB NAME
                    <input
                      name="name"
                      required
                      maxLength={40}
                      defaultValue={selectedClub.name}
                    />
                  </label>
                  <label>
                    DEFAULT FORMATION
                    <select
                      name="default_formation"
                      defaultValue={selectedClub.default_formation}
                    >
                      {adminFormations.map((formation) => (
                        <option key={formation} value={formation}>
                          {formation.endsWith("-standard")
                            ? formation.replace("-standard", " Standard")
                            : formation}
                        </option>
                      ))}
                    </select>
                  </label>
                  <fieldset className="admin-club-tactics">
                    <legend>DEFAULT TEAM TACTICS</legend>
                    {adminTacticOptions.map((tactic) => (
                      <label key={tactic.key}>
                        {tactic.label}
                        <select
                          name={`tactic:${tactic.key}`}
                          defaultValue={
                            selectedClub.default_tactics[tactic.key]
                          }
                        >
                          {tactic.options.map(([value, label]) => (
                            <option key={value} value={value}>
                              {label}
                            </option>
                          ))}
                        </select>
                      </label>
                    ))}
                  </fieldset>
                  <label>
                    CHANGE REASON
                    <input
                      name="reason"
                      required
                      minLength={3}
                      maxLength={1000}
                    />
                  </label>
                  <button type="submit">SAVE CLUB</button>
                </form>
                <div className="admin-division-swap">
                  <div>
                    <small>DIVISION MEMBERSHIP</small>
                    <strong>{selectedClub.division}</strong>
                  </div>
                  <label>
                    SWAP WITH CLUB
                    <select
                      value={swapClubId}
                      onChange={(event) => setSwapClubId(event.target.value)}
                    >
                      <option value="">Choose another division…</option>
                      {clubs
                        .filter(
                          (club) => club.division !== selectedClub.division,
                        )
                        .map((club) => (
                          <option
                            key={club.source_team_id}
                            value={club.source_team_id}
                          >
                            {club.name} · {club.division}
                          </option>
                        ))}
                    </select>
                  </label>
                  <button
                    type="button"
                    disabled={!swapClubId}
                    onClick={() => void swapClubDivisions()}
                  >
                    SWAP DIVISIONS
                  </button>
                </div>
                <div className="admin-player-list">
                  {selectedClub.players.map((player) => (
                    <button
                      type="button"
                      aria-pressed={
                        selectedPlayer?.source_player_id ===
                        player.source_player_id
                      }
                      key={player.source_player_id}
                      onClick={() => setSelectedPlayer(player)}
                    >
                      <strong>{player.name}</strong>
                      <span>
                        {player.country} · age {player.age}
                      </span>
                    </button>
                  ))}
                </div>
                {selectedPlayer && (
                  <form
                    key={`${selectedPlayer.source_player_id}-${selectedPlayer.age}-${selectedPlayer.country}-${selectedPlayer.current_level}-${selectedPlayer.potential_level}`}
                    className="admin-player-editor"
                    onSubmit={(event) => void savePlayer(event)}
                  >
                    <header>
                      <div>
                        <small>PLAYER PROFILE</small>
                        <h3>{selectedPlayer.name}</h3>
                      </div>
                      <button
                        type="button"
                        onClick={() => setSelectedPlayer(null)}
                      >
                        CLOSE
                      </button>
                    </header>
                    <label>
                      PLAYER NAME
                      <input
                        name="name"
                        required
                        minLength={2}
                        maxLength={80}
                        defaultValue={selectedPlayer.name}
                      />
                    </label>
                    <div className="admin-player-basics">
                      <PlayerAgeSlider initialAge={selectedPlayer.age} />
                      <label>
                        COUNTRY
                        <select
                          name="country"
                          required
                          defaultValue={selectedPlayer.country}
                        >
                          {countries.map((country) => (
                            <option key={country} value={country}>
                              {country}
                            </option>
                          ))}
                        </select>
                      </label>
                    </div>
                    <fieldset className="admin-level-sliders">
                      <legend>PLAYER LEVELS</legend>
                      <PlayerLevelSlider
                        label="CURRENT ABILITY"
                        name="current_level"
                        initialLevel={selectedPlayer.current_level}
                      />
                      <PlayerLevelSlider
                        label="POTENTIAL ABILITY"
                        name="potential_level"
                        initialLevel={selectedPlayer.potential_level}
                      />
                      <p>
                        Saving recalculates the detailed skill profile using the
                        player&apos;s level, age and existing positional
                        strengths.
                      </p>
                    </fieldset>
                    <label>
                      CHANGE REASON
                      <input
                        name="reason"
                        required
                        minLength={3}
                        maxLength={1000}
                      />
                    </label>
                    <button type="submit">SAVE PLAYER PROFILE</button>
                  </form>
                )}
              </>
            ) : (
              <p className="admin-data-empty">
                Select a club to edit its identity, default formation and
                players.
              </p>
            )}
          </div>
        </div>
      </section>

      <footer className="admin-footer">
        <span>ADMINISTRATOR ACCESS ONLY</span>
        <span>Idle timeout: 30 minutes</span>
      </footer>
    </main>
  );
}

function PlayerLevelSlider({
  label,
  name,
  initialLevel,
}: {
  label: string;
  name: string;
  initialLevel: PlayerLevel;
}) {
  const [levelIndex, setLevelIndex] = useState(
    Math.max(0, playerLevels.indexOf(initialLevel)),
  );

  return (
    <label className="admin-level-slider">
      <span>
        {label} <strong>{playerLevels[levelIndex]}</strong>
      </span>
      <input
        type="range"
        min={0}
        max={playerLevels.length - 1}
        step={1}
        value={levelIndex}
        onChange={(event) => setLevelIndex(Number(event.target.value))}
      />
      <span className="admin-level-scale">
        <small>NOT BAD</small>
        <small>ACE</small>
      </span>
      <input type="hidden" name={name} value={playerLevels[levelIndex]} />
    </label>
  );
}

function PlayerAgeSlider({ initialAge }: { initialAge: number }) {
  const [age, setAge] = useState(Math.max(18, Math.min(40, initialAge)));

  return (
    <label className="admin-level-slider">
      <span>
        AGE <strong>{age}</strong>
      </span>
      <input
        name="age"
        type="range"
        min={18}
        max={40}
        step={1}
        value={age}
        onChange={(event) => setAge(Number(event.target.value))}
      />
      <span className="admin-level-scale">
        <small>18</small>
        <small>40</small>
      </span>
    </label>
  );
}

function App() {
  if (window.location.pathname.includes("/admin")) {
    return <AdministrationShell />;
  }
  return <PlayerGame />;
}

export default App;
