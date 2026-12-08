# Pending native first-friendly wire proof021

This standalone test uses the actual native Security signer, Apple/session driver, private broker, load and first-friendly controllers, shared admission, receipt/summary decoders and file journal. Production code, app target, root signed-wire proof, installed app and user/UI fixtures are unchanged.

In a coordinator-assigned serial window, run focused relay tests:

```sh
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s app/tools -p test_native_pending_match_relay.py
```

After independent source review, the coordinator runs the actual proof using a clean isolated backend at immutable13be5b8, four unused explicit loopback ports and a NEW evidence directory:

```sh
DEVELOPER_DIR=/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer \
PYTHONDONTWRITEBYTECODE=1 python3 app/tools/test_native_pending_match_wire.py \
  --backend /absolute/isolated/thegafferweb \
  --evidence /absolute/new/pending021-evidence \
  --first-port 18831
```

The parent compiles a temporary executable; no generated build output belongs in the repository. `--compile-only /absolute/temporary/path` on the new shell runner is a compile gate, not an HTTP pass. The existing backend's explicit signed FIX-J02 fixture opens actual career version2. One real registration grants500, one deliberate native load leaves499, and the first friendly remains fixed-4 at expected2/result3.

The relay is the broker's one configured origin for bootstrap, auth, cookies/CSRF, owned reads, load and exact match receipts/summary. It forwards only to one parent-owned loopback upstream. Native generates its UUID once and pauses before returning it to the real owner; parent privately arms that exact key. There is no public control endpoint or native trust selector. Before-forward makes zero upstream match forwards; after-commit fully reads upstream200 then drops the socket without headers. Any physical resend is counted and fails the proof.

Two independent fresh fixture lifetimes use the same journal and database throughout each lifetime. Parent SIGKILLs the native child after dispatch-unknown in both cases and after positive receipt observation/before acknowledgement in the committed case. Fresh executables explicitly sign into the same owner; startup never resends/autoacknowledges. Before-forward stays unresolved through two fresh executables, including valid public not_observed and blocked command/resume assertions. After-commit requires a new explicit latest Check and distinct Confirm after failed/malformed/latest-candidate, view and account/epoch negatives; only then free compact recovery occurs.

The third executable first attempts Resume and a syntactically valid stale/test Confirm before any new Check; both must reject while exact journal bytes stay unchanged and unacknowledged, with no new native UUID. The parent independently requires one total physical match attempt for the entire lifetime. The stale test token is not a recovered or exported secret capability.

The outsider negative uses the fixture's existing seeded alpha/password headless test API, privately supplied in process environment. This is infrastructure only, not a product password sign-in or second Apple identity. The actual owner always uses the fixed signed Apple fixture. Ready owner IDs are mandatory positive safe integers; nullable email never means nullable identity.

Private DER is read once from the backend's inherited anonymous pipe. Secrets stay in process memory/environment, never ordinary files/args/JS/output. Logs contain only fixed milestones, public IDs/digests, exact physical request counters, signal exits and sanitized private effect/table hashes. Backend snapshots are independent effects oracles, never native recovery authority. Existing fixture oracles do not expose per-snapshot row counts; no such claim is made.

Focused relay tests use a toy upstream and prove policy/counters only. The actual parent must pass before any real HTTP/process result is recorded. Fresh authentication and a memory store do not prove Keychain, installed-app recovery, trusted WebKit frame/UI, live Apple, reinstall, device protection, physical devices or power-loss durability. The existing first-owner full replay is separate; lost replies honestly recover compact score/commentary without fabricated frames. No weekly/Decision/second-friendly POST is enabled or sent by this proof.
