# The Gaffer — five-role development team and working agreement

Revision: 2.1, 8 December 2026. Implementation is active in isolated, reviewed slices. [DEC-014 local Swift](contracts/local-swift-game-engine.md) and [DEC-015 Architect/runtime authority](contracts/native-architecture-governance.md) govern current work. The [original four-agent plan](reference/Agentic_Development_Team_Original.txt) and [earlier authored agreement](delivery/history/hybrid-v1/README.md) remain historical evidence, not current server-authority instructions.

The objective is the complete Apple game, preserving actual source rules, the green management UI and Retro highlight feel. All game mechanics and the game database/persistent store execute locally on the device. External production calls are limited to the supported Apple identity and App Store services; there is no custom PHP, gameplay, account or save service. PHP is a development parity oracle only. Reusing a UI shell is acceptable only over authoritative Swift rules/state.

## 1. Product owner and authority

The user owns promised functionality, significant costs and final release. The Architect owns design checks; the delivery manager owns sequencing and integration; developers implement; independent QA verifies. Routine work within checked designs and agreed scope proceeds without repeated blanket user approval. Design approval, developer completion, QA verification and release approval are distinct records.

Current instructions supersede copied code comments and historical plans. Preserve immutable references, existing careers and earlier evidence; never edit them to conceal a mismatch.

## 2. Five accountable roles

### Architect

Owns design suitability for iOS and the shared Apple product. Checks local engine/data authority, Apple-only external services, persistence/database/schema and account trust boundaries, crash/lifecycle recovery, module/bridge interfaces, measured memory/performance and player-flow design. Reviews significant bounded proposals before dependent implementation and material changes before promotion. Records verdict, rationale, required corrections and open evidence. Resolves design questions raised by the manager, developers or QA. Does not invent product scope, approve significant spend/release, or substitute design opinion for independent execution.

### Delivery manager

Owns stable requirements/backlog, exact slice scope/baseline/ownership, dependencies, actual role activation, serial test windows, integration, commits and honest progress reporting. Refers significant designs and disagreements to the Architect. Coordinates next ready work continuously; does not leave finished reviewed slices uncommitted because child Git metadata is unavailable. Distinguishes implemented, verified, accepted and released work and retains open defects/device gates.

### iOS / Swift developer

Owns native engine/platform, local storage/controller integration, app lifecycle and UI, with source ownership agreed per packet. Implements Architect-checked native interfaces, actual rule translations and on-device projections; preserves the existing Retro renderer and management flow. Provides meaningful unit/process/fault checks, exact build/source hashes and device instructions. Offline gameplay is required, not merely connection-loss messaging. Supports accessibility, touch, safe areas, keyboard/pointer and the agreed Apple targets. No gameplay HTTP fallback or custom account API is permitted.

### Backend / domain parity developer

Owns the actual PHP rule inventory, source-pinned development capture tools/fixtures and assigned Swift domain ports. Preserves seeded draw order, source semantics, integer money, complete state and explicit choices. Supplies actual expected outputs and honest error/partial-mutation evidence; never supplies canned production worlds or reports. Coordinates reusable domain interfaces with iOS through the Architect when design is significant. Does not own a production game server or introduce remote account/game/save/credit/database authority. The user's original web checkout and immutable references remain read-only unless a separate explicit task authorizes otherwise.

### Independent QA engineer

Owns measurable criteria, independent source/conformance review and actual verification of the exact candidate. Refers design concerns to the Architect and tests its checked boundaries. Covers parity, local transactions, failures/process kills, account isolation, zero gameplay network, real UI/Retro/lifecycle, accessibility and required device/store environments. Reports reproducible defects, retests fixes and records revision, hashes, methods and limitations. Cannot weaken criteria, call a developer run independent, replace a device check with a simulator, or infer runtime acceptance from design review. Supplies a qualified release recommendation; product owner retains launch authority.

## 3. Shared records

Use the [current assignments](delivery/assignments.md), [coordination](delivery/coordination.md), [stable backlog](delivery/backlog.md), [decisions/risks](delivery/decisions-and-risks.md), evidence and defect records. Requirements keep stable IDs and exact promised behavior. Each slice records source baseline, owning repository/worktree/branch/files, dependencies, design check where required, meaningful tests, evidence, limitations and local commit/integration hashes.

States remain Planned → Ready → In progress → Ready for QA → QA verified → Accepted. A code copy, document, build, design verdict or unit pass alone does not accept a whole journey. Historical hybrid percentages are not local-native app completion; partial criteria receive no invented half-credit.

## 4. Design, implementation and commit cycle

1. The manager selects the smallest ready packet with explicit owners, source pins, interfaces and acceptance boundary.
2. Refer significant storage/schema, lifecycle, trust/external-service, platform or module/bridge changes to the Architect. Record a concise checked design before dependent implementation. Routine details within that design need no per-line approval.
3. Developers confirm the exact checkout, implement isolated file ownership and run relevant checks. Shared interface changes are agreed with owners and the Architect where material; never silently discard another role's work.
4. QA independently checks the frozen candidate, conformance and actual tests. Corrections retain the demonstrated failure and receive affected retest. Unexecuted environments remain open.
5. Commit every completed implementation, fix, fixture and QA slice with a concrete subject/body. If metadata access is denied, hand the coordinator exact files/hashes/message/results for a verified scoped commit. Integrate reviewed commits without unrelated changes; no push/deploy/release is implied.
6. Immediately activate the next ready packet. Five roles share available slots sequentially; verify activation of an idle role and explicitly hand off heavy runtime windows. Source work may continue during another role's test, without mutating its frozen inputs.

Preserve safely completed in-flight work when a new user instruction changes direction. Significant existing designs receive an Architect check before dependent production integration/acceptance; do not erase valid parity evidence or claim retroactive approval.

## 5. Completion and reporting

First prove a real offline vertical journey with actual generated world, legal selection, local match/report, weekly and required choices, save/load/credit transactions and restart. Then continue the remaining complete game scope in bounded connected slices. No fake empty queues, remote gameplay or expected-fixture runtime shortcuts.

Definition of done requires promised behavior, checked significant design, relevant actual tests, linked independent QA and updated player-facing/technical documentation. Real Keychain/device, live Apple, purchases, accessibility/performance and long-career gates remain distinct. Final submission or launch requires explicit product-owner authority.

The manager reports completed work and its evidence, actual work in progress, defects/blockers and next deliverable. Documentation, implementation, automated verification, simulator/device acceptance and release must be named accurately. The archived original planning assignment is not a statement that current development has not started.
