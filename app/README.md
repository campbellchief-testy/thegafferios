> **DEC-014 CURRENT ARCHITECTURE:** the complete game is being ported to local Swift. PHP is a parity oracle only; gameplay/save/load/credit APIs and the hybrid setup/assessment below are historical, not the selected production engine. See [local architecture](../docs/contracts/local-swift-game-engine.md) and the revised local backlog. Existing reference coverage/business rules remain in force; old hybrid evidence is not local-engine completion.

# Apple player client and WebKit packaging spike

The complete captured `PlayerGame` client is now included behind a fail-closed platform boundary. This is source reuse and a real-player-client build, not a connected career or a selected production shell.

## Current entrypoints

- `/` opens the game connection screen. No connection is configured by default, no credentials form is shown, and no API request is made. The actual searchable game manual is available offline from this screen.
- `/?preview=1` opens the separately labelled development gallery and immutable match replays. Illustrative gallery values are not a delivered Office/career.
- `/e2e/player-game.html` is a development-only API fixture harness. It mounts the actual `PlayerGame` save room with synthetic numeric career records and the original screen routing. `?payment-return=1` tests an enabled web catalogue and Stripe-return-shaped URL while native commerce remains disabled. This page is not a production build entry and does not verify a server session/ledger.

The current replay catalogue has **14 report cases: 12 real engine-generated reports and two explicitly derived compatibility/presentation cases**. See the canonical [fixture provenance](../fixtures/README.md). Reports load as separate chunks; the full player client, manual and development preview are also lazy-loaded.

## Complete source reuse and intentional adaptations

`client/upstream.json` records source and runtime hashes for the 58-file `PlayerGame` import graph, the original global entry stylesheet and the captured generated API type reference: **60 source/support files, 59 unchanged and one adapted**. Nine pinned upstream regression suites are recorded separately. The supplemental generated types are not imported by PlayerGame and retain the captured contract's eight known operation omissions; they are not advertised as the complete current API. The web administrator application and authoritative PHP engine are not imported into the client.

The unchanged code includes the actual Office, squad, selection, reports, market, finance, youth, board/career, competitions/history, manual and match presentation code. Imported screen code is not evidence that its backend/native acceptance criteria have passed.

Only `PlayerGame.tsx` is deliberately adapted:

- Replace module-local fetch/CSRF/document-cookie behavior with an injected request seam. The actual component enforces the read-only policy itself, so an injected provider cannot bypass the gate.
- Remove Stripe checkout/return execution, disable Store purchase buttons and label displayed prices as web reference prices. In-game chairman/finance data and source reference content remain available; Apple prices, receipt handling and manual adaptations are not claimed complete.
- Export its existing `UserManual` renderer for offline help; generated manual content remains byte-identical.
- NATIVE-CAREER-LOAD-015 removes the legacy load POST and JavaScript UUID. The real Save Room uses a separate five-action native capability: deliberate Load career, Check saved load, Continue to career, or free Resume saved career. Mount/hash/library refresh cannot start or acknowledge a load. Seven existing projections are read between matching career versions, with current wallet fetched independently; account/epoch scopes isolate local drafts and replay caches. Missing capability, journal errors, stale contexts or version races keep Office unloaded. The exact adapted file hash is in `client/upstream.json`.

NATIVE-FIRST-FRIENDLY-016C adds one separate `firstFriendly` capability. Only the existing first-friendly kickoff can begin a match; native owns the UUID, fixed fixture index, receipt and acknowledgement. A still-live confirmed begin reply proceeds to one free resume. Lost/unknown results require Check saved match and View saved result; a restored confirmed result requires explicit Resume. Original validated full reports retain the actual source preview, lineups and Retro renderer. Recovered compact summaries show saved score/commentary with an unavailable-replay label and never enter MatchViewer. Both result types require current owner/epoch/view checks, a coherent seven-projection saved version and an independently current wallet before presentation. Generic requests and every other command remain GET-only/disabled.

Browser firstfriendly fixtures use actual controlled synthetic HTTP pre/post projections, original engine report and public compact summary; only unrelated market catalogues are removed for size. Their hashes and adaptations are pinned under `client/e2e/fixtures/`. The bridge is mocked: these checks do not prove native admission/receipt/debit/restart, Apple sign-in/grant or device acceptance.

NATIVE-WEEKLY-018C adds the separate five-action `weeklyAccounts` capability at the actual post-match Continue/accounts handler. Native owns the durable match source and operation UUID; the client sends only expected version at an explicit begin. The legacy market-tick POST, JavaScript weekly UUID and 409 changed-version resubmission are removed. Normal confirmed begin resumes once for free; unknown/restored accounts use explicit Check, Continue or Resume. The strict twelve-field server effect maps directly to the existing Cash-flow report. Seven projections and a separate current wallet must agree with the weekly result version before presentation. Restored weekly state takes priority over old match/load continuation, so weekly version3 never reopens immutable match version2. Current queue reads are coherent and fail closed; their generic renewal/academy routes remain disabled; supported native Club Decisions use the separate capability below. Historical acknowledged ledger state is retained when leaving its presentation.

Weekly browser fixtures retain the actual signed synthetic Apple fixture's source match, pre/post public projections, wages/income/transfer ledger and499-credit wallet. Only unrelated market catalogues and HTTP metadata are removed. A final-action playback cursor shortens the browser presentation path; it never authorizes financial dispatch. Native source binding, receipt acknowledgement, crash/admission and real target/provider/device acceptance remain separate gates.

NATIVE-DECISION-018C adds the five exact `clubDecisions` actions at the existing expired senior renewal/release and three academy review handlers. Terms and fees come only from the player's explicit source controls; native owns source/weekly/operation identities. A rejected renewal is a saved game outcome with actual counteroffer/attempt data, never a transport retry. Full fixed17 effects retain explicit null inactive branches and exact saved fee ledger. Normal confirmed begin resumes once; unknown outcomes require Check/Continue, and acknowledged read failures permit only free Resume. Coherent seven-model/current-wallet hydration and matching actual queue counts precede UI updates. Latest Decision recovery takes priority over old weekly/match/load versions, and the final no-pending snapshot opens the real saved Office. All other generic mutations remain denied.

Decision fixtures preserve actual FIX-J02 stages4/5/6/7: weekly, rejected and agreed renewal, then explicit academy retention. Only unrelated market catalogues are removed; byte-identical projections are deduplicated by hash. Capture and backend evidence paths/hashes are recorded separately. Browser native actions are mocked and are not native admission/receipt/provider/device/full-journey acceptance. Failed/released contract and signed/released academy schema branches have bounded unit coverage; the actual browser journey covers rejected/agreed/retained outcomes.

The original global `index.css` retains web root/rem/heading/reset structure and is loaded before the green `PlayerGame.css` and native foundation styles. Its starter variables are not the game's palette: the existing `.retro-app` aliases and nine green game tokens remain authoritative. The native host's safe-area treatment remains provisional until phone testing; no native project settings changed in this port.

## Requests enabled and gated

Only an explicitly injected provider can make allowlisted GET reads: current account, career setup/library/show, career economy/living views, five football read models, credits and catalogue/chairman data. The default disconnected entry does not instantiate a connected game. The native cookie/CSRF broker and identity confirmation remain separate gates; no bearer endpoint, global fetch patch or credential storage is invented here.

**Generic requests remain GET-only**: login/register/logout, create/delete career, chairman redemption, web orders and the six versioned families (match, live management, economy, living career, manual save, season completion). Unsupported paths/methods and GET bodies fail before invoking the provider. Ordinary loads have a separate narrow native capability only; native UUID, journal, receipt acknowledgement and free continuation stay owned by the native flow. Its mocked browser/unit checks do not close actual current-target load, loss, restart or Apple provider acceptance.

The [typed career transport](client/src/platform/README.md) remains disconnected. No GET, `openCareer` or legacy UI uncertainty reset calls `acknowledgeSavedState`. Copied source flows that clear legacy UI uncertainty on reads cannot clear the transport's separate recovery lock. Operation-specific saved-state reconciliation, safe lifecycle persistence and controlled transaction tests are still required before commands are connected.

## Build and check

```sh
npm --prefix app/client ci
npm --prefix app/client run build
npm --prefix app/client test
npm --prefix app/client run test:e2e
npm --prefix app/client run dev -- --port 4173
```

The lockfile is committed and dependencies are ignored. The coordinator [verified a clean install/build and 89 tests](../docs/qa/evidence/clean-lockfile-build.json) at the preceding committed transport slice without copied node_modules. This port adds no dependency; its current build, expanded tests and independent review are recorded with this slice's handoff. The E2E suite uses port 4183; local server/browser execution requires the applicable environment access.

## Apple prototype

```sh
./app/prepare-apple.sh
DEVELOPER_DIR=/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer \
  xcodebuild -project app/apple/TheGaffer.xcodeproj -scheme TheGaffer \
  -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath app/apple/build CODE_SIGNING_ALLOWED=NO build
```

`prepare-apple.sh` replaces only generated `app/apple/Web` assets. Open `app/apple/TheGaffer.xcodeproj` in Xcode Beta for the shared scheme. The iOS 17/macOS 14 deployment values are provisional spike settings, not a final support/accessibility decision. No shipping icon, production signing or store setup is provided.

The coordinator observed an actual **Xcode UI My Mac build and native WebKit replay run**; [the recorded evidence](../docs/qa/evidence/coordinator-native-mac-smoke.json) identifies that older generated foundation bundle and its limits. It is not a native retest of this full-client port, later focus corrections or API integration. Initial CLI builds encountered exit 143/CoreSimulator IPC; direct native Swift source checks separately compiled macOS and iOS Simulator SDK outputs. CLI/iOS runtime, physical device, audio/lifecycle, frame pacing, VoiceOver and purchase gates remain open.

## Ownership and next delivery

The iOS worktree owns `app/client` and this file in the current packet. Frozen references, live web/backend files, canonical report fixtures are unchanged. Next: independently verify the port/boundary, prove the native cookie broker/approved identity against a controlled backend, then connect owned-career reads and explicit transaction reconciliation. The complete saved-career → watched match → accounts/Club Decisions journey remains unaccepted.

## Restricted native connection checkpoint

The Apple host now includes an explicit native connection-test sheet and restricted read/status bridge. Credentials stay in native controls; the default build has no server. See [native connection setup and exact verification limits](apple/NativeSession/README.md). The client mounts the actual read-only PlayerGame only after active native identity, serializes screen reads and discards stale-account replies. All game changes and purchases remain blocked. No copied PlayerGame runtime file changed in this packet.

The coordinator separately verified 14 actual Foundation HTTP checks against an isolated Laravel server using mock secure storage. The current bridge preparation passes 103 native checks, 211 client tests, production build and Mac/iOS Simulator source checks. Actual WebKit frame behavior, Keychain persistence, native UI, safe areas and device checks remain open. The current host preserves platform safe areas; the earlier prototype's `.ignoresSafeArea` was removed.

The supported first-friendly navigation does not require an unavailable transfer-inbox write. After verified load and empty Decision/weekly/match stages, an actual next fixture of -4 uses the existing Continue → Pick team → season preview → explicit kickoff path. Pending offers are unchanged, and offer review is visibly unavailable. Pending native recovery retains priority. The actual FIX-J02 initial version2 navigation fixture pins the pending offer and499-credit balance; its mocked unknown begin reply proves reachability and one deliberate dispatch only.

NEXT-FRIENDLY-019C3 connects only the second friendly (-3/round2) through the reviewed `beginNext` adapter; the first action stays fixed to -4/round1. Continue requires an explicitly resumed coherent native latest checkpoint, current required queues cleared, and match status empty. Native final admission owns cycle closure, source identity, version and UUID; the UI never converts confirmed history to empty. All family statuses are queried before historical continuations, so pending match2 wins over older Decision/weekly outcomes; new match8, weekly9 and explicit academy10 use their own source/version. Full original frames still use LineupPreview/Retro renderer; a compact receipt result stays labelled summary only.

Client status and resume/hydration commits require the original operation generation, hash and identity, including same-career/same-hash reopen. Explicit career open/kickoff clears current presentation without deleting native history. Owned zero-game contract totals reconcile the actual receipt; only owned adult expired contracts and actual pending review flags gate the next fixture. Native weekly submission cannot be triggered by a presentation countdown; Continue remains an explicit tap. Browser fixtures pin actual reviewed two-cycle HTTP data with original canonical/receipt/report hashes, remove unrelated market arrays only and deduplicate identical projections. Mocked bridge, display-edge and deferred-reply variants do not claim native pending-fault/device acceptance.

THIRD-FRIENDLY-020D source preparation adds the explicit `beginThirdFriendly` action for actual fixture -2/round3 through the existing Continue/team/preview/kickoff path. The adapter accepts only correlated (-4,1), (-3,2), (-2,3) full/compact results; native retains fixture/source/version/UUID authority. First/second fixtures and renderer are unchanged. Source codec tests are synthetic boundary checks. The third fixture extractor pins the genuine reviewed003 capture and selects its original canonical by the completed receipt operation ID, excluding rejected third intents. It preserves actual home2–1Q.P.R/495frames/30actions, release10, weekly12 ledger and queue-empty continuation without inventing another decision. Browser native actions remain mocked; native runtime acceptance remains separate. Committed new fixture provenance will use portable capture labels, hashes and source revisions rather than local paths.

FOURTH-FRIENDLY-022 source preparation adds only explicit `beginFourthFriendly` for correlated -1/round4, preserving the first three actions. Fourth preparation/kickoff/Continue requires every actual pending incoming offer to have `reviewed === true`; missing or malformed reviewed values do not satisfy this gate. Genuine standalone HTTP002 stage12 retains three unreviewed offers and remains blocked with a truthful unavailable inbox. No review flag, offer suppression or positive combined UI journey is fabricated. Standalone full/compact fourth codec and free-recovery data is distinct from future supported review→fourth UI acceptance.

OFFER-REVIEW-023 connects the explicit **Keep offers open & return to office** action to a strict native review capability. Native owns original source/weekly/batch/UUID, while the client sends only current expected_version and never changes flags locally. Confirmed original live begin may sequence one free coherent seven-projection/current-wallet resume; unknown/restored outcomes require explicit Check/Continue/Resume. Review status joins serialized all-family recovery, with actual latest-source authority and view/epoch/generation guards. The genuine combined003 capture keeps3offers pending/reviewed after review13 and preserves the new unreviewed market-4-3 after fourth14/weekly15; no review16 is invented. Browser mocks remain separate from native/UI acceptance.
