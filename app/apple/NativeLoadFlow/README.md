# Standalone load-session orchestration (preparation)

This packet implements a standalone typed coordinator around the committed load journal through an injected session port. There is no native/network implementation of that port. It does not change the private session broker, app target, WebKit, PlayerGame or any route allowlist. The backend's real load-receipt HTTP proof is a prerequisite to wiring a transport. No business write is enabled by a protocol/mock implementation.

## Minimal port

The future native port owns four operations: obtain the current already-verified canonical account/server context and session epoch; make one exact typed load attempt; look up the exact load receipt; read the saved career with free GET. It accepts no arbitrary URL, method, caller headers, cookies or command body. It receives the original journal intent, preserving UUID case. Missing/uncertain authentication returns no verified context.

A one-use dispatch permit binds the exact intent, canonical scope, native session epoch and durable dispatched journal revision. Only a newly prepared intent that has also durably advanced to dispatched can create that permit. The future production port must recheck the actual current journal revision and session context, then consume it immediately before its single network attempt, after local validation. Passing a cached revision without that recheck is not the eventual integration contract. Recovery/startup cannot recreate a permit. Calling a mock port in a test is not an actual backend load.

## Explicit flow

1. A deliberate new load supplies the career and original secure UUID. Check verified context, prepare the journal, recheck context, durably mark dispatched, then invoke the port once. A second command/restart cannot resend it. A local predispatch failure or explicit server rejection is retained distinctly; lost/invalid/uncertain replies remain unresolved. A received POST200 alone does not acknowledge anything.
2. Receipt observation is a separate operation: durably begin a new generation, recheck the verified scope/epoch, look up only the same career/key, then pass the exact returned receipt data object and source scope to the journal. Failed/negative/malformed/out-of-order receipts never release the lock. No unrelated saved-state GET substitutes for this step.
3. Explicit acknowledgement rechecks the same current session context and presents the latest successful observation to the journal. The confirmed resolution stays durable. It cannot start another paid load.
4. An explicit noncharging continuation performs a fresh free saved-career GET, validates matching numeric career ID, positive safe version and state object, and rechecks context before consuming the continuation. Before returning the body, it also checks that the durable intent/revision still belongs to this consumed continuation; a concurrent new load invalidates an older delayed free-read result. A failed or malformed read preserves confirmed state. The body is returned transiently for the eventual UI and never stored in the journal. A consumed resolution can still identify a free resume after an interruption between consuming and displaying; it never triggers a new load automatically.

Context changes invalidate receipt candidates while preserving domain records. Authentication expiry can clear native auth state, but logout/login/free reads never erase domain uncertainty. Historical receipt balance is never presented as the current wallet.

## Later private-session changes, outside this preparation slice

`SessionBroker.request` currently marks **every POST** as `authDispatched`. Adding a load path to that method unchanged would incorrectly turn a domain failure into uncertain sign-in. The later approved adapter needs an explicit read/authentication/domain-load request classification. Only authentication requests affect `uncertainAuthentication`; domain outcome persistence belongs to the journal. A definitive401 can clear verified auth while retaining the pending load.

Add only the exact typed native load POST and new owner-scoped receipt GET to the native policy after actual backend handoff, not a generic POST proxy. Reuse the existing private cookie/XSRF assembly, actor admission, bounded reply parser and redirect/TLS policy. Check context and consume the one-use permit at the last predispatch point; classify preflight failure separately from any outcome after the network attempt. Disable all automatic resend. No JavaScript auth, native UI load button, create/match/commerce route or transport recovery acknowledgement is added here.

The eventual app integration also needs a single private journal directory, lifecycle context invalidation, actual Keychain/trusted-WebKit/crypto evidence and an explicit load UI that resumes confirmed or consumed records through free GET. Those are follow-on criteria, separate from mock fault orchestration tests.

## Standalone fault checks

```sh
DEVELOPER_DIR=/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer \
  ./app/apple/test-native-load-flow.sh
```

The tests use the real temporary journal store and a mock session port. They count admissions, simulated dispatches, receipt lookups and free reads; inspect retained journal phases; and exercise exact UUID/revision/context permit binding, duplicate consumption, interrupted attempts, predispatch storage failure, changed identity, newer negative/malformed/failed observations, explicit acknowledgement, restart continuation, failed consume and delayed free-read races. The suite does not call a URLSession or backend. It does not retest the earlier journal SIGKILL matrix as an orchestration claim.

Independent QA identified the consumed-resume race during source review: an awaited free GET could overlap a deliberate new intent. The implementation now checks durable intent/phase/revision before returning that body's data, with a targeted delayed-read regression. Actual backend receipt HTTP proof, native request classification/permit consumption, real Keychain/WebKit/crypto, UI/device flow and full saved-career gameplay remain separate gates.

Developer checkpoint: **89 standalone orchestration checks pass**, and release Mac14/iOS17 Simulator SDK source checks pass. These checks completed before independent QA execution; they establish the injected-port implementation, not actual native/network behavior. The prior completed journal/session/client suites were not rerun for this separate slice.
