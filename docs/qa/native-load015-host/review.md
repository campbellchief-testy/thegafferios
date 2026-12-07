# LOAD015 native host independent QA

Result: PASS for bounded source and focused native model checks. No blocking finding in this frozen candidate. This does not accept a connected career or release journey.

## Frozen candidate

Actor checkout: `work/agents/ios`, branch `delivery/ios-foundation`, parent `514fa89bf9312d79427b2c5aa1742a71e7736274`. All 13 delivered files and 14 additional dependency files matched the supplied SHA-256 manifest before and after QA. The focused runner compiled and ran from a separate pinned copy; developer source was not edited. Complete file hashes are in evidence.json.

## Focused execution

`DEVELOPER_DIR=/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer sh work/native-load015-host-qa/pinned/app/apple/test-native-load-bridge.sh` exited 0: **73 checks passed**. Real temporary journal files, actual broker/flow/port and synthetic Foundation URLProtocol responses; mock secure storage. Tests cover exact parser and replies, native UUID/ownership ordering, POST200 unresolved, double begin, failed and overlapping later lookup, cross-instance generation, explicit durable confirmation, free GET failure/retry, reconstructed owner resume, prepared/rejected/corrupt fail-closed, final dispatch/ack hook and broker admission.

## Source review

- NativeCareerLoadController validates actual broker account/epoch and trusted access, checks owned career with the real GET route, then mints one native UUID. Existing unresolved state blocks a replacement intent. The real durable LoadJournal, LoadFlow and NativeCareerLoadPort are used.
- Five exact typed actions reject extra keys, booleans, fractions and unsafe integers. Eight common reply keys encode nullable fields explicitly; only receipt check adds an opaque confirmation and resume adds career identity/version. Raw receipts, private UUID/permit/ack, cookies and historical balance are absent.
- POST200 remains unknown in frozen015. Only the latest completed receipt produces a canonical 43-character random confirmation. New/failed/overlapping check, durable revision/generation change, altered view/context or invalidated access prevents reuse. Confirm consumes the native candidate, uses the journal authorization hook inside the locked transition, and broker admission prevents authoritative identity/epoch mutation throughout acknowledgement. Both optional hooks preserve existing caller defaults.
- Confirmed/consumed resume uses the free read only, rechecks intent/phase/revision and actual context before returning, and retains durable state across read failure. Controller reconstruction uses the real saved journal; this is not an app-process relaunch test.
- Real WebKit frame/view/origin/binding validation precedes typed parsing. Readiness/document fences invalidate on sign-out/background/readiness loss, document navigation/commit and view dismantle. Normal hash navigation is intentionally retained. Final success paths repeat context/fence checks. Generic player requests remain read-only and domainWritesEnabled remains false.
- Journal scope hashes canonical server plus account into private Application Support storage. Directory ownership/0700 and regular-file ownership/0600 checks, no-follow opens, advisory lock, checksummed schema, fsync/rename/directory fsync and poisoned failures preserve fail-closed durable recovery. Authentication clearing does not erase domain journal files.
- Target PBX file references, build files, source phase and group include all four journal files plus flow, port, bridge types and controller. Current Apple game readiness continues to require provider/session identity and separately fetched wallet; frozen host does not introduce a readiness bypass.

## Limits and open acceptance

Full Mac DEBUG and iOS Simulator Release graph typechecks, plutil, and the 89/90/103 compatibility results are developer-attributed; QA did not rerun them. Existing independently reviewed client protocol was not retested. Actual Apple provider, Keychain, WK frame/navigation/hash, current-target Office, true process termination/relaunch, connected Laravel receipt/debit/loss cases, device/accessibility and complete first-playable-match acceptance remain open. No GUI inspection occurred because the Mac was locked. UX017 positive-path streamlining is outside this freeze.

Source review and 73 controlled checks support integration of this bounded host slice; they do not establish actual money movement or runtime UI behavior.
