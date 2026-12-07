# The Gaffer Web

## Phased implementation and deployment plan

**Plan version:** 1.0  
**Companion specification:** `web/docs/The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md`

**Target:** React/TypeScript client, Laravel/PHP backend, MySQL/InnoDB, Linux VPS  
**Status:** Proposed  

---

## 1. Purpose

This plan turns the web specification into bounded implementation slices. Each slice must leave the repository buildable, tested and deployable. Later work may refine an earlier system, but no phase may depend on an unverified placeholder for data integrity, authentication, payments or deterministic game rules.

The ZX Spectrum Next game remains a separate product and reference implementation in the `thegaffernext` repository. This repository contains only the web product. Shared fixtures or generated source data may be imported deliberately, but the web build never writes into or depends on the NextBASIC working tree at runtime.

### 1.1 Delivery rules

- Complete phase entry gates before feature slices begin.
- Keep slices small enough to review and verify independently.
- Add or update automated tests in the same slice as behaviour.
- Never defer ownership checks, transaction boundaries or save recovery to a later hardening pass.
- Keep the PHP domain free of Laravel, Eloquent, HTTP and system-clock dependencies.
- Keep the TypeScript match renderer non-authoritative.
- Use integer arithmetic for money, probability basis points and simulation values.
- Use migrations for every MySQL schema change.
- Keep production releases reversible at the application layer.
- Record decisions that change the specification in `web/docs/decisions/`.

### 1.2 Slice completion standard

A slice is complete only when:

- Its production code, migrations and configuration are present.
- Unit/integration tests cover its success and important failure paths.
- Static analysis, formatting and existing tests pass.
- API changes are reflected in OpenAPI and generated TypeScript types.
- Security and ownership cases are tested where applicable.
- Operational effects, new secrets, jobs or migrations are documented.
- The result has been exercised through the user-facing path when one exists.
- Acceptance evidence is recorded in the slice document or pull request.

### 1.3 Status notation

- `[ ]` not started
- `[~]` in progress
- `[x]` complete and verified
- `[!]` blocked; reason must be recorded

---

## 2. Planned repository layout

```text
thegafferweb/
  web/
    backend/                        Laravel/PHP application
    frontend/                       React/TypeScript/Vite application
    contracts/                      OpenAPI and contract-generation config
    deploy/
      nginx/                        example virtual host
      php-fpm/                      pool recommendations
      systemd/                      queue/scheduler unit examples
      scripts/                      idempotent deploy/health/rollback helpers
    fixtures/                       cross-language deterministic fixtures
    docs/
      The_Gaffer_Web_Product_and_Technical_Spec_v1.1.md
      The_Gaffer_Web_Implementation_Plan_v1.0.md
      decisions/                    web architecture decision records
      runbooks/                     deploy, backup, restore, incident response
```

Generated dependencies, environment files, compiled assets and real secrets are never committed.

---

## 3. Environment strategy

### 3.1 Local development

Local development provides PHP, Composer, Node/npm, MySQL and a mail catcher. A checked-in example environment contains safe dummy settings. Developers can start the backend, frontend and worker without knowledge of production secrets.

The preferred setup may use Docker Compose for local dependencies, even if production uses native VPS services. The application must not depend on Docker-specific hostnames or behaviour.

### 3.2 Automated test environment

CI creates a clean MySQL database, runs every migration, imports fixed game-data fixtures and executes PHP, TypeScript, contract and browser tests. It must not use SQLite as a substitute because locking, JSON, constraints and transaction behaviour must match MySQL.

### 3.3 Staging

Staging uses the production build and deployment process with separate secrets, database, email sink/provider mode and payment sandbox. It contains fictional/test data only. Every production release candidate is deployed to staging first.

### 3.4 Production

Production uses the VPS's installed PHP runtime and existing MySQL service. The application is published at `https://thegafferfootballgame.co.uk/game/` from `/var/www/vhosts/thegafferfootballgame.co.uk/httpdocs/game/`. The exact web-server, PHP-FPM, worker and scheduler arrangement is verified during Phase 0. The frontend is served as versioned static assets from the same origin and `/game/` base path as the PHP application.

No production database, email or payment credential is reused outside production.

---

## 4. Phase overview

| Phase | Outcome |
|---|---|
| 0 | Risks, VPS facts and rule baselines are captured |
| 1 | Buildable web skeleton, CI and deployable health check |
| 2 | Approved-user authentication and administrator control |
| 3 | Safe per-user careers, snapshots, autosaves and load credits |
| 4 | Versioned football data and deterministic world foundation |
| 5 | Authoritative PHP match engine and complete-season skeleton |
| 6 | Playable retro management interface |
| 7 | Continuous full-match 22-player presentation |
| 8 | Contracts, transfers and club finance |
| 9 | Development, youth, boards, careers and stadiums |
| 10 | Paid credits and chairman entitlements |
| 11 | Accessibility, security, performance and operational hardening |
| 12 | Staged production deployment and launch |

---

## 5. Phase 0 — Discovery and baselines

### Entry gate

- Access to the repository and current specification.
- Read-only access to relevant VPS configuration or an operator-supplied inventory.

### Slice 0.1 — Record VPS baseline

- [x] Record `/var/www/vhosts/thegafferfootballgame.co.uk/httpdocs/game/` as the publication path.
- [x] Record that PHP is installed and an existing MySQL database is ready.
- [x] Record Ubuntu 24.04.5 LTS, 2 CPU, 3.8 GiB RAM, no swap and 94 GiB available disk.
- [x] Record exact selected runtimes: Plesk PHP 8.4.26 FPM, Composer 2.10.3, MariaDB server 10.11.14, Nginx 1.30.5 and Apache 2.4.58.
- [~] Record how TLS, DNS, firewall, backups and deployment currently work; public DNS, Let's Encrypt TLS, forced HTTPS, the canonical Plesk WWW root, Nginx→Apache→PHP-FPM arrangement and same-owner `/game/` release symlink are verified. The owner deferred firewall inventory to pre-production hardening; backups remain pending. The subscription system user has no interactive shell.
- [x] Confirm systemd and cron are available; Supervisor is absent. The PHP Redis extension is available, but Redis service use is not required initially.
- [x] Confirm `https://thegafferfootballgame.co.uk/game/` as the same-origin deployment URL.
- [~] Record MySQL backup size, retention and off-VPS copy mechanism; Plesk currently reports 0 B of local backup files, while schedule, retention, remote destination and restore process remain pending.
- [x] Create and verify the dedicated `admin_thegafferweb` database and `gaffweb` application user through Plesk; `utf8mb4`/`utf8mb4_unicode_ci`, local-only access, privilege review and password rotation are complete, and authenticated PHP 8.4 integration passed.
- [x] Enforce and verify strict SQL mode for the Laravel MariaDB connection before running migrations.
- [x] Record mail-provider and payment-provider choices as decisions, not assumptions; ADR 0003 deliberately defers both and keeps registration/commerce disabled until their later gates.

**Acceptance:** `web/docs/decisions/0001-vps-runtime.md` contains the verified inventory and selected deployment method without secrets. Known facts are recorded now; remaining checks must be completed before Phase 0 exits.

### Slice 0.2 — Freeze web rule baseline

- [x] Identify which current Python/Next tests are authoritative gameplay references.
- [x] Export representative club, player, calendar, finance and match states as neutral JSON fixtures.
- [x] Define integer ranges, basis-point rules and the seeded RNG algorithm.
- [x] Catalogue intentional differences between current implementation and web specification.
- [x] Assign a `game_data_version` and initial `save_schema_version`.

**Acceptance:** running the fixture generator twice produces byte-identical canonical fixtures.

### Slice 0.3 — Architecture proofs

- [x] Prove React/Vite can call a protected Laravel session endpoint using same-origin credentials and the `/game/` base.
- [x] Prove MySQL row locking and optimistic version conflict behaviour on the real VPS MariaDB service.
- [x] Prove compressed snapshot write, checksum verification and rejection of a corrupt snapshot payload.
- [x] Prove one PHP-seeded match fixture is stable across repeated runs.
- [x] Prove a TypeScript renderer can consume a sample timeline without calculating results.

**Acceptance:** all five proofs run in CI and have recorded outcomes.

### Phase 0 exit

The runtime, deployment method, deterministic boundary and highest-risk database/presentation assumptions are known and tested.

---

## 6. Phase 1 — Application foundation

### Slice 1.1 — Web workspace

- [x] Create the `web/backend` Laravel application.
- [x] Create the `web/frontend` React/TypeScript/Vite application.
- [x] Create the `web/contracts`, `web/fixtures` and `web/deploy` areas.
- [x] Add root commands for install, format, lint, test and build without changing existing Next commands.
- [x] Pin PHP and npm dependencies through lock files.

**Acceptance:** a clean checkout can install and build both applications from documented commands.

### Slice 1.2 — Quality gates

- [x] Configure PHP formatting and Larastan/PHPStan analysis at strict level 8.
- [x] Configure TypeScript strict mode, Oxlint and Prettier formatting.
- [x] Add PHPUnit, Vitest and Playwright foundations.
- [x] Add CI jobs for PHP, frontend, OpenAPI and existing project tests.
- [x] Cache Composer and npm dependencies without caching build outputs as source of truth.

**Acceptance:** CI starts from an empty dependency cache and passes twice.

### Slice 1.3 — API contract

- [x] Establish `/api/v1` and a standard success/error envelope.
- [x] Define validation, authorization, conflict and idempotency error shapes.
- [x] Add deterministic OpenAPI validation/generation checking.
- [x] Generate TypeScript API types and fail CI on drift.
- [~] Add request IDs from Nginx/Laravel through structured logs; Laravel now validates or creates the ID, adds it to log context and returns it in headers/envelopes, while the Nginx forwarding directive belongs to the staging deployment slice.

**Acceptance:** one health/read endpoint and one validated command are exercised by generated TypeScript types.

### Slice 1.4 — Database and configuration

- [x] Configure MySQL/InnoDB/`utf8mb4` and strict mode.
- [x] Establish migrations, factories and seeders.
- [x] Validate required environment variables during boot.
- [x] Add health and readiness checks for PHP, MySQL and migrations.
- [x] Add safe local mail and queue configuration.

**Acceptance:** migrations build a clean database and the readiness endpoint fails safely when MySQL is unavailable or migrations are behind.

### Slice 1.5 — First staging deployment

- [x] Create Nginx and PHP-FPM examples.
- [x] Create deploy, health-check and rollback scripts.
- [x] Create queue worker and scheduler service examples.
- [x] Deploy the health endpoint and static shell to staging.
- [x] Confirm HTTPS, headers, logs and static cache behaviour.
- [x] Verify assets, router navigation, API calls, authentication redirects and generated links work beneath `/game/`, not only at `/`.

**Acceptance:** one command/process deploys the same tested build to staging and rollback restores the previous application release.

**Verified 18 October 2026:** release `20261018211454-aa45101` deployed successfully, passed the live shell, API, readiness, security-header, immutable-asset and authentication-redirect checks, then rolled back cleanly to healthy release `20261018211349-aa45101`. A subsequent health check passed with the former release retained as standby.

### Phase 1 exit

**Complete.** The repository contains a clean, typed, tested application skeleton that can be deployed and rolled back without gameplay code.

---

## 7. Phase 2 — Identity, approval and administration

### Slice 2.1 — Users and sessions

- [x] Add users, roles, account states and session persistence.
- [x] Implement email/password login and logout with Argon2id.
- [x] Add CSRF, secure cookies, login throttling and generic failure messages.
- [x] Prevent pending, rejected and suspended accounts from creating sessions.
- [x] Revoke all sessions after password reset or suspension.

**Acceptance:** authentication state transitions and session revocation pass HTTP and browser tests.

### Slice 2.2 — Registration and verification

- [x] Add registration with normalized unique email.
- [x] Send hashed, expiring, single-use verification tokens.
- [x] Move verified registrations to `pending_approval`, not `active`.
- [x] Add resend controls with throttling.
- [x] Add password-reset request and completion.

**Acceptance:** verification cannot be replayed and never bypasses administrator approval.

**Complete 18 October 2026:** registration preserves the entered email for display while enforcing normalized uniqueness, verification and reset secrets are hashed/expiring/single-use, generic resend/reset responses prevent account discovery, and verification can only enter the administrator approval queue.

### Slice 2.3 — Administrator bootstrap and authorization

- [x] Add a deployment CLI command for the first administrator.
- [x] Implement separate administrator policies and route guards.
- [x] Create the retro administration shell.
- [x] Add actor/target/request/reason audit records for mutations.
- [x] Add stronger administrator session timeout configuration.

**Acceptance:** a normal user cannot invoke or infer administrator endpoints by direct request.

**Complete 18 October 2026:** the one-time console bootstrap creates the first verified active administrator and its audit record; administrator API and shell routes use an explicit policy, return `404` to ordinary users, enforce a separate 30-minute idle timeout and expose the initial protected retro control-room shell.

### Slice 2.4 — Approval queue

- [x] List verified pending registrations.
- [x] Approve or reject with an audit reason.
- [x] Grant the initial 50 load game credits exactly once during approval.
- [x] Notify the user of approval/rejection through queued mail.
- [x] Make approval idempotent under retries/concurrent requests.

**Acceptance:** duplicate approval produces one activation and one 50-credit ledger grant.

**Complete 18 October 2026:** approval locks the account row and atomically creates one wallet, one unique initial-grant ledger record, one activation and one audit record; repeated decisions are idempotent and decision mail uses the configured queue.

### Slice 2.5 — Administrator invitations and user control

- [x] Invite/add a user by email using a hashed expiring token.
- [x] Let the recipient set their own password.
- [x] Support explicitly pre-approved or approval-queue invitation modes.
- [x] Resend/revoke unused invitations.
- [x] Suspend/reactivate accounts without deleting data.

**Acceptance:** invitation, expiry, revocation, suspension and reactivation journeys pass end to end.

**Complete 18 October 2026:** administrators can invite in either approval mode, replace or revoke unused tokens, search accounts, suspend with immediate session revocation, reactivate and send audited password-reset requests; all mutations require confirmation and a reason.

### Phase 2 exit

Only verified, administrator-approved users can log in. Administrators can safely control access and every mutation is auditable.

**Implementation complete 18 October 2026.** Identity, verification, approval, initial credits, invitations, suspension/reactivation, administrator authorization and audit trails are implemented and tested. External email delivery remains an operational configuration gate under ADR 0003; until a provider is selected, production continues to use the non-delivering `array` mailer deliberately.

---

## 8. Phase 3 — Careers, saves and credits

### Slice 3.1 — Career ownership and library

- [x] Create career metadata and ownership tables.
- [x] Add empty-career creation through a domain/application command.
- [x] Build the signed-in user's career library.
- [x] Enforce ownership in policies, repositories and query scopes.
- [x] Add explicit tests attempting cross-user reads and mutations.

**Acceptance:** no API accepts an object ID as proof of ownership.

### Slice 3.2 — Snapshot format

- [x] Define canonical JSON encoding and snapshot schema header.
- [x] Compress snapshots into MySQL `LONGBLOB`.
- [x] Store SHA-256, uncompressed length, compression algorithm and generation.
- [x] Validate completely before reconstitution.
- [x] Add forward-only save migrator registration.

**Acceptance:** golden saves round-trip byte-for-byte at the canonical-data level and corrupt snapshots fail closed.

### Slice 3.3 — Atomic generations and recovery

- [x] Add career head/current/previous snapshot references.
- [x] Write new snapshots before advancing the head.
- [x] Lock the head row and compare optimistic version.
- [x] Recover automatically from an invalid newest generation.
- [x] Preserve at least one known-valid previous generation.

**Acceptance:** simulated failure at each write step leaves a valid recoverable career.

### Slice 3.4 — Autosave and manual saves

- [x] Autosave accepted commands and completed matches without consuming credits.
- [x] Add named manual save slots.
- [x] Make save creation/overwrite and credit use one transaction.
- [x] Add idempotency keys so retries cannot double-charge.
- [x] Expose last successful save and recovery status.

**Acceptance:** failures, retries, two tabs and zero-credit state behave exactly as the specification defines.

### Slice 3.5 — Credit ledger and administration

- [x] Add wallet projection, immutable ledger and unlimited entitlement.
- [x] Record grants, consumption, reversal and administrator adjustment.
- [x] Require a reason for administrator adjustments.
- [x] Show balance/history in player and administrator interfaces.
- [x] Add reconciliation command that detects projection/ledger drift.

**Acceptance:** wallet balance is reproducible from its ledger and cannot be changed without a ledger entry.

### Phase 3 exit

Each approved user has an isolated, recoverable save library with correct autosave and manual-save credit behaviour.

**Implementation complete 19 October 2026.** Careers are owner-scoped, snapshots are canonical/checksummed gzip payloads with atomic current/previous heads, corrupt newest generations recover automatically, and named manual saves use an idempotent credit transaction. The player library exposes save health and balance; administrators can audit and adjust credits with mandatory reasons; `gaffer:credits-reconcile` detects ledger projection drift. Game commands and completed-match workflows introduced in later phases must call the free autosave boundary after each accepted state change.

---

## 9. Phase 4 — Football data and deterministic world

### Slice 4.1 — Data compiler

- [x] Define web schemas for clubs, players, divisions, competitions and configuration.
- [x] Import/reconcile existing fictional source data.
- [x] Validate IDs, squad sizes, positions, ranges and division counts.
- [x] Generate an immutable versioned game-data bundle and checksum.
- [x] Bind each new career to one game-data version.

**Acceptance:** bad source data fails the build with a precise error; valid output is deterministic.

### Slice 4.2 — PHP domain primitives

- [x] Implement typed IDs, Money, Season, GameWeek and position/value enums.
- [x] Implement the specified seeded RNG and named random streams.
- [x] Implement immutable command results and domain events.
- [x] Port cross-language golden fixtures.
- [x] Ban accidental wall-clock and non-seeded random use in the domain.

**Acceptance:** PHP reproduces every Phase 0 deterministic primitive fixture.

### Slice 4.3 — Clubs, squads and players

- [x] Reconstitute club/player state from the data bundle.
- [x] Implement the ordered ten-word player-skill scale from Ace to None and stable assessment error.
- [x] Implement the ordered club-reputation words: World, Continental, National, Regional, Local, Obscure and Minnow.
- [x] Implement position/foot/proficiency rules.
- [x] Implement registration and team validity.
- [x] Create read models for clubs, squad and player dossier with names alongside every internal club reference.

**Acceptance:** population, position coverage, ratings and selection fixtures match the defined baseline; every player-facing skill is one of Ace, Supremo, Superb, Excellent, Very good, Good, Not bad, Bad, Terrible or None, reputation uses its defined words, and no club ID appears as display text.

### Slice 4.4 — Calendar, fixtures and competitions

- [x] Implement dated fixture slots and idempotent world ticks.
- [x] Generate league fixtures and tables.
- [x] Add FA Cup, League Cup and play-offs.
- [x] Add four pre-season friendlies and eligible replacement friendlies.
- [x] Add National League exchange and settlement skeleton.

**Acceptance:** a headless season completes with valid fixtures, tables, promotion/relegation and cups.

### Phase 4 exit

The backend can create a complete, deterministic football world and advance a headless season without match depth.

**Implementation complete 19 October 2026.** The web game compiles the authoritative fictional club population imported from `thegaffernext`, verifies it into the immutable `next-world-v1` bundle and binds every new career to its checksum and deterministic seed. New careers contain 116 clubs, 2,320 registered players, balanced league fixtures, four friendlies, both cups, play-offs and the National League settlement boundary. Owner-scoped APIs and the retro browser expose only club names and the specified descriptive skill/reputation vocabularies.

---

## 10. Phase 5 — Authoritative match and season engine

### Slice 5.1 — Lineup and strength

- [x] Validate XI, bench, formation, availability and goalkeeper.
- [x] Calculate position-weighted unit contributions.
- [x] Apply proficiency, fitness, form, confidence and home advantage once.
- [x] Apply formation-aware tactical coherence to unit contributions, control,
  chance creation and defensive exposure.
- [x] Produce explainable development diagnostics without exposing them to players.
- [x] Port representative Next/Python match fixtures.

**Acceptance:** valid lineups are stable and invalid lineups fail with user-actionable reasons.

### Slice 5.2 — Six-phase match engine

- [x] Implement territorial control, chance frequency/quality and conversion.
- [x] Add score-aware mentality and fatigue.
- [x] Add goals, saves, injuries, cards and dismissals.
- [x] Apply the confirmed pre-match formation and tactics to the authoritative result.
- [ ] Make live substitutions and queued tactical changes authoritative for only
  the remaining match through resumable simulation state.
- [x] Add extra time and penalties for knockout matches.

**Acceptance:** fixed-seed results and event summaries are stable and internally consistent.

### Slice 5.3 — Timeline expansion

- [x] Expand phases into possessions and linked action chains.
- [x] Assign stable action IDs, clock positions, participants, zones and outcomes.
- [x] Add restarts, set pieces, offsides, fouls and stoppages.
- [x] Add routine/promising/major/critical importance.
- [x] Generate structured commentary data separately from rendered prose.

**Acceptance:** every action references a valid on-pitch player and respects possession/period/substitution rules.

### Slice 5.4 — Playback equivalence

- [x] Implement full-match, key-actions, critical-only and instant modes over one timeline.
- [x] Implement assistant decisions for instant results.
- [x] Add legal decision boundaries and resume tokens.
- [x] Reconcile scorer, assist, card, injury and substitution records.
- [x] Prove display speed and filtering cannot alter state.

**Acceptance:** all playback modes reach the same final state for the same seed and decisions.

### Slice 5.5 — Complete season and reports

- [x] Integrate match results with calendar and competitions.
- [x] Add match report, ratings and Man of the Match.
- [x] Add AI-only bulk resolution using the same core rules.
- [x] Add team/player season statistics.
- [x] Run deterministic full-season fixtures.

**Acceptance:** a saved career can complete, close, reload and settle a full season without divergence.

### Phase 5 exit

The PHP backend is the complete authority for matches and a full season. Rendering can now be built against a stable timeline contract.

**Implementation complete 19 October 2026.** The PHP domain validates named match squads, calculates explainable unit strength, and resolves the six-phase simulation into one deterministic structured timeline. Full, key-action, critical-only and instant playback are projections of that same result. Match commands are owner-scoped and atomically autosaved; season resolution uses the identical engine for league fixtures, cups and play-offs, producing tables, reports, ratings, player/team statistics and settlement without exposing internal diagnostics.

**Tactical coherence extension complete 20 November 2026.** The batch engine now evaluates the confirmed tactics as a system within the selected formation. Contradictory combinations reduce the relevant player-unit contributions, possession control and chance quality or increase defensive exposure. A named deterministic chance stream preserves the established football RNG sequence. Live replay controls remain presentation/state management until the unchecked resumable-simulation item above is delivered.

**Defensive-shape extension complete 20 November 2026.** `5-3-2` and `5-4-1` now have authoritative role maps, responsive pitch layouts, API validation and seeded-club availability. The coherence model pairs stay-back football with half-pitch coverage and playing safe, and push-forward football with full-pitch pressure and the offside trap. Reversed pairings carry bounded unit, chance-creation and exposure penalties; a compact back five receives a low-block benefit and loses that natural advantage when pushed forward.

---

## 11. Phase 6 — Playable retro management client

### Slice 6.1 — Design system and application shell

- [x] Implement palette, typography, windows, rules, selection bars and key legend.
- [x] Add responsive navigation and route/error boundaries, including a context-sensitive Continue action that prioritises unresolved decisions and is unavailable during live matches.
- [x] Add keyboard, pointer and touch input abstractions.
- [x] Add large-text and reduced-motion settings.

**Acceptance:** components meet focus, contrast and semantics requirements at target viewports.

### Slice 6.2 — Dashboard and library

- [x] Build login, registration status and save library.
- [x] Build dashboard with next fixture, inbox, form/table and board/finance summary.
- [x] Render team names through the shared club-name formatter everywhere; use `My Club` or `Unknown Club` as appropriate and never expose a club ID.
- [x] Show autosave/manual-save/credit state.
- [x] Add loading, empty, stale-conflict and recoverable-error states.
- [x] Verify browser back/forward behaviour.

**Acceptance:** a player can log in, choose a career and understand the next required action without documentation; all team references use names and no internal club identifier appears in visible or accessible interface text.

### Slice 6.3 — Squad and player dossier

- [x] Build dense squad list and filters.
- [x] Build word-first qualitative skill displays with accessible segmented bars for every named skill type in squad and transfer player dossiers; never render raw numeric ratings.
- [x] Show condition, contract, role, statistics and availability.
- [x] Preserve list context while moving between players.
- [x] Add keyboard-first navigation.

**Acceptance:** squad evaluation is complete by keyboard and screen reader using the defined skill words without raw hidden ratings.

### Slice 6.4 — Team selection and tactics

- [x] Build formation board, player picker and comparison panel.
- [x] Assign and swap players in explicit pitch roles, with word-and-colour suitability that affects match strength.
- [x] Present the tactical pitch vertically with the goalkeeper at the bottom, attackers at the top and every shirt annotated with its standard shorthand; support Standard, Diamond and Wingers 4-4-2 plus 4-2-3-1 and 4-3-2-1 variants.
- [x] Support click/tap, keyboard assignment and optional drag/drop.
- [x] Show invalid XI and unavailable-player warnings immediately.
- [x] Persist a draft locally and accepted selection on the server.
- [x] Add opponent preview and initial tactics.

**Acceptance:** a valid matchday squad can be selected at all target viewport sizes.

### Slice 6.5 — Competitions and reports

- [x] Build tables, fixtures, results and cup rounds.
- [x] Build match report and player ratings.
- [x] Build club/season statistics and honours.
- [x] Use semantic tables with compact mobile alternatives.
- [x] Add stable deep links within an owned career.

**Acceptance:** core season information is navigable without exposing another user's career.

### Phase 6 exit

The game is playable end to end with instant/text match presentation and the complete retro management interface.

**Implementation complete 19 October 2026.** The responsive TypeScript client now provides the approved-manager login and registration journey, save library, retro office dashboard, word-first squad dossiers, keyboard/touch team selection and tactics, named competition views, fixture/result screens and authoritative text/instant match reports. Hash routes preserve owned-career navigation, local drafts survive refreshes, display accessibility settings are built in, and no team identifier is rendered to the interface.

---

## 12. Phase 7 — Full-match renderer

### Slice 7.1 — Pitch and sprite foundation

- [x] Create original pitch tiles and directional player/goalkeeper sprites.
- [x] Implement distinguishable team-kit patterns and a high-contrast ball.
- [x] Render 22 players, officials if included, ball and static pitch at target frame rate.
- [x] Implement whole-pitch and action-follow cameras.
- [x] Keep controls/commentary in semantic DOM.

**Acceptance:** representative low/mid/high-end devices hold the agreed frame-rate budget with 22 players.

### Slice 7.2 — Action choreography

- [x] Map zones and actions to deterministic player/ball paths.
- [x] Stage off-ball formation, marking, support and transition movement.
- [x] Add passes, carries, crosses, shots, saves, tackles and clearances.
- [x] Add restarts, corners, free kicks, penalties and throw-ins.
- [x] Prevent visible teleportation inside active sequences.

**Acceptance:** every golden timeline renders coherently and the ball always has a clear state.

### Slice 7.3 — Playback controller

- [x] Add pause/play and 0.5×/1×/2×/4×/maximum speed.
- [x] Add skip sequence and next-promising-action.
- [x] Buffer timeline windows and resume at action boundaries.
- [x] Handle tab backgrounding and refresh without duplicating events.
- [x] Keep authoritative match clock separate from animation time.

**Acceptance:** arbitrary speed/pause/refresh sequences reach the same report and career version.

### Slice 7.4 — Commentary and tactical intervention

- [x] Render rolling action chains and detailed commentary.
- [x] Highlight referenced players briefly.
- [x] Add commentary importance filters.
- [x] Pause playback and persist live formation, tactical and substitution changes.
- [ ] Resume authoritative simulation at legal boundaries so live commands alter
  future actions without rewriting completed events.
- [x] Force required decision pauses for injuries/dismissals/goalkeeper loss.

**Acceptance:** visible action, commentary, decisions and final report reconcile exactly.

### Slice 7.5 — Replays, sound and accessibility

- [x] Add labelled/skippable critical-incident replays.
- [x] Add original effects, crowd and music with independent controls.
- [x] Add reduced-motion camera/movement mode.
- [x] Add text-only match presentation over the same timeline.
- [x] Batch polite live-region announcements.

**Acceptance:** full match is usable with motion disabled, sound disabled or screen reader enabled.

### Phase 7 exit

A user can watch the entire match with continuous movement, detailed rolling actions and live decisions without creating a second simulation engine.

**Implementation complete 19 October 2026.** The named authoritative timeline now drives a responsive whole-pitch renderer with 22 patterned player sprites, officials, deterministic ball paths, camera modes, event-boundary playback and refresh recovery. Rolling filtered commentary, critical replays, touchline queues, required incident pauses, independent audio controls, reduced-motion and text-only presentation all consume the same settled match result; the browser never recalculates an outcome.

---

## 13. Phase 8 — Transfers, contracts and finance

### Slice 8.1 — Contracts and registration lifecycle

- [~] Implement terms, expiry, renewal, refusal and cooldown; terms, renewals, refusal and cooldown are implemented, while expiry rollover remains in Phase 9's multi-season lifecycle.
- [x] Implement wage hierarchy and promises.
- [x] Add free-agent signing and release compensation.
- [~] Integrate registration limits and season rollover; the human club now enforces a 25-player selectable main squad inside a 35-player combined main/reserve limit, with overflow signings assigned to reserves and rollover remaining tied to the Phase 9 season transition.
- [~] Build contract UI and administrator diagnostics; the manager UI is complete and cross-career administrator diagnostics remain a release-hardening concern.

### Slice 8.2 — Market discovery and bids

- [x] Add listed-player, free-agent and club-squad browsing.
- [x] Implement listed/unlisted valuation and acceptance curves.
- [x] Reserve human transfer cash for pending bids.
- [x] Prevent identical-bid rerolls and same-window resale.
- [x] Build bid and negotiation journeys, including a distinct post-acceptance contract offer with wage, term, role, signing-on fee and server-calculated agent fee.

### Slice 8.3 — Offers and AI market

- [x] Add listed and out-of-the-blue offers.
- [x] Add bounded calendar transfer tick and AI transfer power.
- [x] Apply squad, registration, affordability and queue limits.
- [x] Add incoming-offer UI and atomic completion.
- [x] Verify no human fixture can cause an extra world tick.

### Slice 8.4 — Finance ledger

- [x] Implement integer money ledger and category postings.
- [x] Add gate, commercial, operating and wage flows.
- [~] Add budgets, projections, overdraft, embargo and corrective sales; budgets, overdraft and embargo are live, while longer-horizon projections and forced sales require Phase 9 season progression.
- [x] Integrate transfers/contracts atomically.
- [x] Build finance and cash-flow screens.

### Slice 8.5 — Acceptance

- [x] Run list-to-sign and offer-to-sale journeys.
- [ ] Run full seasons under sustainable and crisis finances.
- [x] Test concurrent bids and failed transaction recovery.
- [ ] Run multi-seed transfer/economic simulations.
- [ ] Confirm bounded tick performance.

### Phase 8 exit

Transfers, contracts and the managed-club economy are complete, conserved and safe under retries/concurrency.

**Core vertical slice implemented 19 October 2026.** Career snapshots now own contract terms, listings, free agents, bids, incoming offers, registration capacity and an integer cash ledger. Accepted transfer bids enter a distinct contract-negotiation stage; the player is registered only after wage, term, squad role, signing-on fee and server-calculated agent fee are accepted and posted atomically. The Market and Finance screens expose these operations without internal club identifiers, and every command uses ownership checks, optimistic versions, idempotent operation keys and autosaves. Phase exit remains open for multi-season sustainable/crisis horizons, multi-seed simulations, bounded-tick profiling, contract expiry rollover, long-range projections and corrective-sale policy alongside Phase 9's living-career calendar.

---

## 14. Phase 9 — Living career

### Slice 9.1 — Development and ageing

- [x] Implement minutes/performance/potential development.
- [x] Add age curves and differentiated decline.
- [x] Add retirement and regeneration.
- [x] Preserve stable qualitative assessments.
- [x] Run population and positional-supply horizons.

### Slice 9.2 — Youth and trials

- [x] Add youth intake/trialist generation.
- [x] Add assessment, trial length and signing.
- [x] Enforce under-18/senior capacity rules.
- [x] Add anti-farming constraints.
- [x] Resolve the under-18 transfer design decision.

### Slice 9.3 — Board and objectives

- [x] Add chairman/board hidden traits.
- [x] Derive squad/stadium expectation and objectives.
- [x] Add confidence, warnings and dismissal.
- [x] Implement mandatory League Two dismissal.
- [x] Build board/objective screens.

### Slice 9.4 — Manager world

- [x] Add AI manager appointments/movement.
- [x] Add unemployment, named applications, three-stage interviews and bounded unsolicited approaches with accept/decline decisions.
- [x] Add bounded history and saturating lifetime counters.
- [x] Add reputation dimensions and career screen.
- [x] Verify continued world advance while unemployed.

### Slice 9.5 — Stadium

- [x] Add demand/cost/approval calculations.
- [x] Add exact commitment and 10–15-home-match construction.
- [x] Add disruption, opening and recurring effects.
- [x] Add infrastructure reputation and board consequences.
- [x] Build stadium request/progress screens.

### Slice 9.6 — Long-career acceptance

- [x] Complete three deterministic 20-season careers.
- [x] Complete 50-, 100- and 200-season automated horizons.
- [x] Verify bounded histories, save size and load time.
- [x] Verify no dead job, calendar, market or competition states.
- [x] Record balance findings and controlled adjustments.

### Phase 9 exit

The game supports a stable, evolving, indefinite managerial career.

**Implementation complete 19 October 2026.** The authoritative season transition develops and ages players, retires and regenerates positional supply, refreshes bounded youth intakes, evaluates board confidence and mandatory dismissal, advances AI manager appointments, generates bounded job approaches, progresses exact-cost stadium construction and rolls the existing football world into the next season. Unemployed managers apply to named vacancies and complete three-stage interviews before appointment; employed successful managers can accept or decline unsolicited approaches. The Career screen and context-sensitive Continue action expose board, youth, interview, approach, manager, vacancy and stadium journeys without internal identifiers. Three seeded 20-season checks plus 50-, 100- and 200-season horizons verify deterministic population continuity, bounded histories and bounded serialized state.

---

## 15. Phase 10 — Commerce and paid chairman unlocks

### Entry gate

- Save/credit ledger is stable in production-like testing.
- Product prices, currency, tax handling, terms and refund policy are decided.
- Payment provider account and sandbox credentials are available.

### Slice 10.1 — Product catalogue and orders

- [x] Add versioned server-side products for 50, 100 and unlimited career loads.
- [x] Add four chairman products and exact injection amounts.
- [x] Create orders using server-side price/currency only.
- [x] Build checkout summary with product and selected-career disclosure.
- [x] Keep commerce feature-flagged off by default.

### Slice 10.2 — Hosted checkout and webhooks

- [x] Integrate provider-hosted checkout.
- [x] Verify webhook signatures against raw bodies.
- [x] Store unique provider event/order references.
- [ ] Make webhook processing idempotent and retryable. Duplicate delivery is idempotent; queued retry/reconciliation remains.
- [x] Show processing/success/failure without granting from browser redirect.

### Slice 10.3 — Credit fulfilment

- [x] Grant 50/100 credits through immutable ledger entries.
- [x] Grant permanent unlimited entitlement.
- [x] Make order completion and fulfilment one transaction.
- [ ] Reconcile provider orders against local fulfilment.
- [ ] Add administrator order/ledger views. The secured support API exists; the admin screen remains.

### Slice 10.4 — Chairman redemption

- [ ] Migrate the implemented single-use entitlements to reusable account-level chairman unlocks.
- [x] Require explicit eligible-career selection.
- [ ] Enforce one cash injection per chairman tier per career while allowing the unlocked tier across multiple careers.
- [x] Apply chairman identity, exact cash and history event atomically.
- [x] Prevent replay/concurrency from applying cash twice.

### Slice 10.5 — Refunds and disputes

- [x] Add reversing entries without deleting history.
- [ ] Define refund/dispute handling for reusable chairman unlocks and careers that already received an injection.
- [x] Handle spent-credit refunds and negative purchasable balance policy.
- [ ] Add administrator reconciliation/support workflow.
- [ ] Test delayed, duplicate and out-of-order provider events. Duplicate events pass; delayed/out-of-order reconciliation remains.

### Phase 10 exit

Sandbox checkout, fulfilment, redemption, refund and reconciliation pass. Real payments remain disabled until Phase 12 launch approval.

**Core implementation updated 8 November 2026.** Catalogue, server-priced Stripe Checkout Sessions, Stripe-hosted payment, verified webhook fulfilment, credit debt reversal and secured commerce support data are implemented behind a disabled-by-default flag. The current single-use chairman entitlement must be migrated to the v1.1 reusable account unlock before launch. Sandbox credentials, sandbox acceptance, queued webhook retry/reconciliation, chairman dispute handling and the administrator support screen also remain before the phase exit can pass.

---

## 16. Phase 11 — Hardening and release candidate

### Slice 11.1 — Security review

- [ ] Threat-model authentication, ownership, saves, administration and payments.
- [ ] Review CSRF, XSS, CSP, session fixation and email enumeration.
- [ ] Review object authorization and mass-assignment protection.
- [ ] Scan PHP/npm dependencies and container/system packages where applicable.
- [ ] Rotate sandbox/test secrets after review.

### Slice 11.2 — Accessibility and responsive acceptance

- [ ] Complete keyboard-only critical journeys.
- [ ] Complete screen-reader tests for forms, tables, dialogs and match log.
- [ ] Validate target viewports and zoom/large-text mode.
- [ ] Validate contrast, patterned status cues and reduced-motion mode.
- [ ] Fix all release-blocking WCAG findings.

### Slice 11.3 — Performance and capacity

- [ ] Measure API p50/p95/p99 on production-like hardware.
- [ ] Profile world tick, match generation, save compression and library queries.
- [ ] Measure frontend bundle, startup and renderer frame time.
- [ ] Add appropriate indexes from measured queries.
- [ ] Establish safe PHP-FPM/worker/MySQL connection limits for VPS memory.

### Slice 11.4 — Operations

- [ ] Complete deploy, rollback, backup, restore and incident runbooks.
- [ ] Add health/readiness, disk, queue, error and backup-age monitoring.
- [ ] Add log retention/redaction and request-ID search.
- [ ] Run an encrypted backup and clean-host restore drill.
- [ ] Test queue restart and scheduled-task failure recovery.

### Slice 11.5 — Release candidate

- [ ] Freeze schema/game-data/save versions.
- [ ] Run all short and long acceptance suites.
- [ ] Deploy release candidate to staging from a clean artifact.
- [ ] Complete administrator and invited-player acceptance journeys.
- [ ] Record known limitations and support procedures.

### Phase 11 exit

The exact release artifact passes security, accessibility, performance, recovery and gameplay gates on production-like infrastructure.

---

## 17. Phase 12 — Production deployment

### Slice 12.1 — Production preparation

- [ ] Confirm DNS and valid TLS.
- [ ] Confirm `/game/` front-controller/rewrite behaviour and prove private Laravel files are not web-accessible.
- [ ] Create least-privilege application database/user.
- [ ] Install production environment secrets outside the repository.
- [ ] Configure PHP-FPM, OPcache, Nginx, worker and scheduler.
- [ ] Confirm encrypted backup and off-VPS destination.
- [ ] Create the first administrator through the deployment CLI.
- [ ] Keep public registration and commerce feature flags off.

### Slice 12.2 — First deployment

- [ ] Put the application into maintenance/prelaunch mode.
- [ ] Back up MySQL and verify backup completion.
- [ ] Upload/select the tested release artifact.
- [ ] Install locked production dependencies and link shared storage/environment.
- [ ] Run migrations once.
- [ ] Atomically switch the current release.
- [ ] Reload PHP-FPM and gracefully restart workers.
- [ ] Run readiness and smoke tests.

**Acceptance:** administrator login, approval queue, career creation, autosave and recovery smoke tests pass over production HTTPS.

### Slice 12.3 — Controlled access pilot

- [ ] Invite a small pilot group manually.
- [ ] Monitor errors, queue latency, MySQL load, disk and backups.
- [ ] Exercise account approval, load credits and complete-match playback.
- [ ] Resolve pilot data-loss/security/recovery defects before expansion.
- [ ] Confirm support and account-suspension procedures.

### Slice 12.4 — Registration opening

- [ ] Enable registration requests while retaining administrator approval.
- [ ] Confirm verification email deliverability and throttling.
- [ ] Monitor pending queue and abuse signals.
- [ ] Confirm privacy/terms/support links.
- [ ] Retain ability to disable registration independently of login.

### Slice 12.5 — Commerce opening

- [ ] Switch provider configuration from sandbox to production.
- [ ] Perform one low-value real purchase and refund with owner approval.
- [ ] Reconcile provider dashboard, order, ledger and entitlement.
- [ ] Enable save-credit products first.
- [ ] Enable chairman products only after redemption/balance review.
- [ ] Monitor webhooks, disputes and fulfilment alerts.

### Slice 12.6 — Post-launch verification

- [ ] Verify the first scheduled backup and off-VPS copy.
- [ ] Verify queue/scheduler work across a restart.
- [ ] Review error/security/payment logs after 24 hours and one week.
- [ ] Run a restore drill from a production-format backup in isolation.
- [ ] Record capacity baseline and next scaling trigger.

### Phase 12 exit

The service is live under controlled registration, recoverable from backup, operationally monitored and able to fulfil enabled products safely.

---

## 18. Deployment procedure

Every routine staging or production deployment follows the same shape:

1. CI builds one immutable release artifact from a tagged commit.
2. CI runs PHP, TypeScript, contract, browser and applicable long-run tests.
3. Operator reviews migrations and release notes.
4. Deployment records the current release and confirms a recent valid backup.
5. New release is unpacked into a timestamped directory.
6. Shared environment/storage paths are linked with restrictive permissions.
7. Locked Composer dependencies and prebuilt Vite assets are verified.
8. Maintenance mode is used only when a migration is not backward compatible.
9. Migrations run once.
10. `current` symlink changes atomically.
11. PHP-FPM reloads and queue workers restart gracefully.
12. Automated health/smoke checks run.
13. On failure, application code rolls back immediately; database rollback follows the documented migration-specific plan rather than an automatic destructive down migration.

### 18.1 Rollback contract

- Application releases are always retained long enough for quick rollback.
- Schema changes use expand/migrate/contract so the previous release remains compatible during the rollback window.
- A deploy never assumes `migrate:rollback` is safe in production.
- Save-schema readers support the immediately previous format until the rollback window closes.
- Failed commerce fulfilment is retried/reconciled, not repaired by deleting orders.
- Rollback success is verified by login, library, load/save and queue health checks.

### 18.2 Backup contract

- Automated daily MySQL backup with encryption.
- Retention appropriate to storage and recovery objectives, documented before launch.
- Periodic off-VPS copy with separate credentials.
- Application release, environment template, game-data bundle and uploaded/generated persistent assets included in the recovery inventory.
- Restore drills use a separate database/host and verify snapshot checksums, users, credits, orders and careers.
- Backups are considered valid only after a successful restore test.

---

## 19. Test matrix by boundary

| Boundary | Required evidence |
|---|---|
| PHP domain | Fast deterministic unit/property/golden tests |
| MySQL repositories | Real-MySQL transaction, lock, constraint and migration tests |
| HTTP/API | Authentication, validation, policy, idempotency and conflict tests |
| OpenAPI | Generated TypeScript types match server contract |
| React | Component interaction, keyboard and accessibility tests |
| Match renderer | Golden timeline, frame budget and visual/playback reconciliation |
| End to end | Registration through season/save/payment critical journeys |
| Long run | 20/50/100/200-season invariant simulations |
| Operations | Deploy, rollback, backup, restore, worker and scheduler drills |
| Security | Threat model, dependency scan and focused authorization tests |

---

## 20. Initial dependency chain

```text
Phase 0 baselines
  → Phase 1 platform/deployment skeleton
    → Phase 2 identity/approval
      → Phase 3 ownership/saves/credits
        → Phase 4 football data/world
          → Phase 5 authoritative match/season
            ├→ Phase 6 management UI
            └→ Phase 7 full-match renderer
                 → Phase 8 market/finance
                   → Phase 9 living career
                     → Phase 10 commerce
                       → Phase 11 hardening
                         → Phase 12 production
```

Within a phase, explicitly independent slices may proceed in parallel only after their shared data contracts are stable. Commerce must not begin before the credit/save transaction model is accepted. The full-match renderer must not define outcomes while the match timeline is still unstable.

---

## 21. Suggested first working milestone

The first meaningful milestone is not a polished dashboard. It is a thin vertical slice proving the architecture:

1. Administrator creates or approves one user.
2. User logs in and sees an empty career library with 50 credits.
3. User creates a career from the versioned fictional database.
4. User selects an existing XI.
5. PHP resolves one friendly into a deterministic timeline.
6. Browser shows the timeline first as text and a schematic 22-player pitch.
7. Result commits as a new checksummed snapshot and autosave.
8. User logs out, returns and resumes the exact career.
9. Deployment to staging and rollback are demonstrated.

This milestone crosses every critical boundary—identity, ownership, MySQL, deterministic simulation, TypeScript presentation, saving and deployment—before broad feature work begins.

---

## 22. Global release gates

The production launch is blocked until:

- [ ] There is no known data-loss or cross-user-access defect.
- [ ] Newest-snapshot corruption recovers automatically.
- [ ] Initial and purchased credits cannot be duplicated through retries.
- [ ] Payment redirects cannot grant products without verified webhooks.
- [ ] All match presentation modes preserve the authoritative result.
- [ ] Three complete deterministic 20-season runs pass.
- [ ] 50-, 100- and 200-season invariants pass.
- [ ] Keyboard and screen-reader critical paths pass.
- [ ] Production-like p95 command latency meets the specification.
- [ ] A production-format backup has been restored successfully.
- [ ] Deploy and rollback have been rehearsed on staging.
- [ ] Administrator, registration, suspension and invitation runbooks are complete.
- [ ] Commerce legal/configuration decisions are complete before real payments are enabled.
