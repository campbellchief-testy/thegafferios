# DomesticCup014: unselected pure rules

This isolated module ports PHP revision `3bb0dc5576841afe3cd68cf4910514b552dc1c67` CupScheduler plus its private reached ClubRecords.ensure/recordCupWinner closure. It is not selected by the app project or LocalRulesInputs. Current selected76/header77, resources, frontend, controller, storage, identity and native career files are unchanged. No database, account, match simulation, score writing, clock/weekly advance, report, UI capability or production progression is introduced.

The six value APIs are `ensureInitialDraws(world:)`, `refreshEntryRounds(world:)`, `advanceCompletedRounds(world:)`, `isFinal(fixture:)`, `isWatchableFinal(fixture:)` and `reservedRounds(world:competition:)`. Mutations return a new LocalWorldState; throws publish no replacement. Unknown read competitions return source false/empty. Strict malformed Swift adapter failures are explicitly adapter policy, not invented PHP exception parity. Numeric field casts preserve the reached PHP integer-read semantics; arbitrary malformed containers are rejected. Calendar dates use source fixed season offsets rather than device dates/locales.

The private scheduler preserves source entry ordering, English Euro entrants only in FA, cup-draw named RNG and Fisher–Yates draws, power-of-two target/offset, playing/byes and appended indices. Existing correct participant membership is sufficient to preserve an opening draw, even if its sides differ from seeded order. Opening repair requires all home scores null plus exact opening round/match count. Legacy final repair requires penultimate round/single fixture/exact true flag/null home score. Any unplayed active member causes date repair for ALL active fixtures, including played members; all-played or empty active lists do not repair dates. Advancement invokes ensure first, checks only source home-score nullity, orders fixture winners then byes, and advances at most one round per cup per call. Final completion empties active indexes and records source season:competition honours, with missing all-club defaults/season_history and existing-honour dedup. A winner already set is skipped without backfilling an honour. European predicates classify read-only flags; Cup Winners’ Cup/UEFA are excluded from watchable finals.

## Genuine oracle capture — separate runtime grant required

The generated development fixture now exists from actual PHP capture. Never fabricate a fixture or use installed career data to close this gate. Capture used the immutable accepted full WorldB fixture SHA `c063501c4ffbdb973016c92ca1ea731131362fc297b3b084a97c65c73e1f0123`, cases0 (custom seed0) and5 (nonzero Euro human club). Inputs are genuine PHP world outputs; expected state is calculated ONLY by actual PHP CupScheduler/ClubRecords methods. The source tool pins the clean PHP revision, four initial actual rule/codec hashes, all dynamically loaded App classes, Composer lock/installed package references/autoload, accepted input oracle, its own source hash and all81 protected current selected paths. It does not boot Laravel, access any database/account, run games or contact services.

The actual inventory is17 source scenarios/20 full postworld steps,168 actual final/watchable predicate vectors and9 reserved-date vectors. Both complete source contexts are embedded once. Each scenario declares its context, exact lossless input patches and input canonical hash; the test runner reconstructs the COMPLETE preworld and Swift verifies its source hash. Every step retains its entire expected postworld, exact return, canonical hash and honest recursive PHP float metadata. These are full-state comparisons, with key/list distinctions, not hashes in place of executable inputs. Derived score/winner edits are labelled scheduler inputs; they are never described as actual played matches.

Scenario coverage pairs independent FA/League branches: custom/Euro refresh and missing opening+repeat; membership-preserving sides and wrong-membership repair; derived exact64-power entrants; played/wrong-round and empty/wrong-count guards; legacy repair/unflagged, played/multiple and wrong-round guards; season3 mixed active-date/all-played behavior; incomplete/already-winner; next round with winners/byes and null-away source asymmetry; both finals with missing records/repeat; existing honour+missing history. Read vectors include domestic/European/unknown competition, true versus integer/string flags and integer/numeric-string/null rounds. Reserved dates cover seasons0/1/3 and unknown competition.

Actual output is62,397,742 bytes (SHA256 `7dcd90984185c5ee7530da774d521333d321468d74a6e549fd06e1510b8447e3`), peak118,472,704 bytes; largest complete reconstructed case8,569,854 bytes. The tool fails BEFORE atomic publication if complete output exceeds the existing100,000,000-byte file bound, retaining prior output unchanged. A larger result requires an exact data-only partition amendment; no output trimming, false float coverage or cap increase. `--verify` recomputes actual source and compares candidate bytes without rewriting the frozen oracle. Source/input/protected guards run before and after capture.

After the coordinator grants the sole PHP512 window:

```sh
php -d memory_limit=512M app/apple/LocalDomesticCup014/capture-domestic-cup.php --oracle-root=/path/to/clean/php3bb --output=app/apple/LocalDomesticCup014/domestic-cup-oracle.json
php -d memory_limit=512M app/apple/LocalDomesticCup014/capture-domestic-cup.php --oracle-root=/path/to/clean/php3bb --verify
```

Actual verify and one fresh scratch capture plus byte comparison passed. Mismatch/nonwriting,256M memory, wrong WorldB and wrong-source-root guards rejected safely with unchanged targets. Exact seven original PHP-executed files, protected81, WorldB, five reached PHP source pins, lock/autoload metadata and120 physical package version/source/dist references remain unchanged. Independent final source/runtime QA remains required. Never silently restamp selected81 guards after app activation; reproduce this unselected packet from its recorded source checkout.

## Focused Swift parity — separate serial grant

```sh
bash app/apple/test-native-local-domestic-cup.sh
# Optional exact actual-fixture location only:
GAFFER_DOMESTIC_ORACLE=/path/to/frozen/domestic-cup-oracle.json bash app/apple/test-native-local-domestic-cup.sh
```

The dedicated runner verifies the fixture’s source/input identity and existing100MB bound, then losslessly extracts complete per-case inputs and outputs into temporary files. It changes no expected fields, numeric types or array order. Each extracted case must fit the existing16MiB value limit; no production codec budget is raised. Swift compiles only reviewed value/RNG/number primitives plus these two new files/tests. Each case is decoded separately to avoid retaining a whole multi-world Swift tree. Tests compare every typed field/array/key and canonical pre/post hash, preserve source-ordered repeat calls, assert input immutability, read predicates/dates and labelled strict malformed adapters. No current app operation, historical broad suite or frontend run is part of this runner.

Developer Swift full parity PASS:2,772,469 typed/canonical/full-world/read-only/strict-adapter checks, all17cases/20source poststeps/168predicate vectors/9reserved-date vectors plus negative value-copy controls. Actual runner exit0 and empty stderr are preserved with PID/start/end/progress logs in the coordinating workspace. The first attempt extracted the fixture correctly but stopped before domain compilation because the default Swift module-cache output was sandbox-denied. A runner-only `-module-cache-path` inside its existing temporary directory corrected that environment boundary; the next run passed without compiler/value/production-rule/expected-output changes. The first executed runner/logs are preserved separately.

The runner pins the observed fixture SHA before extraction and logs unbuffered case/step boundaries. Both production Swift files, PHP capture tool and normative fixture remain byte-identical to the PHP handoff; only test progress, runner hash/cache setup and factual documentation changed. Protected81 and actual source/dependency/input pins were rechecked. These developer passes are distinct from independent final QA and commits, production selection, SQLite/API completion and native device acceptance. No current app/profile/lifecycle action was performed.

## Explicit cup traversal033 — source only

`LocalDomesticCupState(world:cupOrder:)` validates a unique exact cup keyset (missing/null/empty is an empty order; list input requires natural index order). Ordered refreshEntryRounds/ensureInitialDraws/advanceCompletedRounds accept and return this value. Refresh preserves every existing cup position and appends only missing FA Cup then missing League Cup. Ensure/advance traverse that order directly, preserving source fixture append/index/seed consequences.

World-only overloads remain canonical-reopened INPUT adapters: lexical input-map order is chosen before mutation, not after refresh. Thus input containing only League Cup retains League Cup first when missing FA Cup is appended. Raw insertion order requires the explicit state; no hash/count heuristic recovers it. Predicates, read APIs, support rules and kernels remain unchanged.

Existing runtime evidence above belongs to the original014 bytes. This033 propagation is implemented and passed an optional81-source production-only typecheck; runtime remains unexecuted; no tests, captures or runtime work were added. Unit execution is deferred until backend completion; PHP comparison still requires explicit product-owner approval.

Current033 static validation: optional 81-production-source Swift5 typecheck passed; no test executable or unit/runtime/PHP execution occurred. Historical behavioral results remain tied to their original source.
