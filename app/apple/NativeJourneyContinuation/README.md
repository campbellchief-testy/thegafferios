# Per-career post-match source

`NativeJourneyContinuation` retains the exact original first-friendly submission/digest and completed receipt under canonical origin/account/career, independently of the replaceable account match journal. The receipt retains expected/result versions and stable report identity. Nothing is inferred from a score, current career head, browser storage or UUID supplied by JavaScript.

Actual match acknowledgement now runs this ordering under existing broker/view authority and shared command admission:

1. MatchJournal validates the latest exact receipt candidate while its file lock is held.
2. Recheck the view/cancellation fence; atomically persist the per-career **staged** source and expected acknowledgement revision.
3. Recheck the fence again, then persist the actual MatchJournal acknowledgement.
4. Verify that exact durable acknowledged intent/revision and atomically publish its **due** witness.

A failed acknowledgement leaves staged source plus the original unresolved match. Staged is never weekly permission. If a process dies after match acknowledgement but before witness publication, shared admission can finish only the matching existing staged record from the exact durable local acknowledgement. Repeated repair is idempotent and never submits or acknowledges a domain command. Missing, conflicting or corrupt sources fail closed; legacy acknowledged journals without a retained receipt need a later explicit discovery/migration path.

Both actual load preparation/final dispatch and global match replacement require an acknowledged predecessor's witness. A different career may then replace the account match journal while each career retains its own source. The same career's due source cannot be overwritten. All participating writers take shared admission before load/match/per-career file locks; no lock spans an actor await, network request or UI operation.

The match source establishes staged/due authority. Its schema2 settled marker now refers to the separately retained weekly acknowledgement; schema1 remains readable. The companion `NativeWeeklyContinuation` retains the full weekly receipt before acknowledgement and its witness afterward. See [weekly integration](../NativeWeeklyBridge/README.md) for the typed financial boundary. Match continuation keeps its explicit256KiB budget; weekly retention uses its own32MiB file for a bounded16MiB receipt through two unescaped base64 envelopes. Ordinary journal defaults remain8KiB.

Run `DEVELOPER_DIR=/path/to/Xcode.app/Contents/Developer sh app/apple/test-native-journey-continuation.sh`. The tests use real private files and actual SIGKILL subprocesses at staged, acknowledged and witnessed boundaries. The acknowledged-before-witness child executes the production store/core operations directly to stop at that precise boundary; the staged and witnessed children run the actual admission acknowledgement path. These are process durability tests, not physical power-loss, HTTP, Keychain or device acceptance.
