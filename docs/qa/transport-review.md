# Independent QA — IOS-TRANSPORT-002

**Result:** PASS for the corrected disconnected transport module and its injected-adapter fault checks. This packet does not connect the preview, establish native authentication or close complete TASK-013 recovery behavior.

**Exact candidate:** helper SHA-256 `c861e1bae9ee05852c82ec80fca04b422214e240af2759fbf0773e2f7eefa474`; test SHA-256 `f65df528989d84c5ebca552f04cb6f8622ed255c2abc958d36c759bd04f1b4b5`. [Full provenance](evidence/transport-candidate-provenance.json).

Independent QA production build passed. All89 tests passed across5files:46captured renderer regressions and43transport fault cases. [Test output](evidence/transport-independent-regression.log), [build output](evidence/transport-independent-build.log).

## Contract defect found and corrected

BUG-003: the first uncommitted module declared string career IDs and compared them strictly with the saved response. The actual CareerController returns the integer Eloquent key and existing PlayerGame uses numeric IDs. Consequently a legitimate response `{career:{id:1,version:4},state:{...}}` could not be accepted for a string ID, trapping recovery. Fictional `career-1` response data in the first tests hid this mismatch.

QA identified the mismatch against the actual controller/model; the developer confirmed a failing real-integer response regression before fixing it. The corrected boundary uses positive safe integer career IDs throughout, rejects zero/negative/fractional/unsafe/NaN IDs before dispatch, preserves wrong-career checks and passes the actual numeric-response case. Request fault examples now use syntactically valid UUIDs and bid player keys. This is fixed and independently verified on the exact candidate above. Coordinator records transport commit `7fc8890`, integrated as `17f619d`.

## Independent design review

The six versioned career POST resources match the current route inventory. Platform fetch/credentials/CSRF are explicit injections, not invented native session support. The gate is acquired before asynchronous preparation. Preparation/pre-dispatch cancellation releases it without falsely claiming an uncertain mutation; after-dispatch network/abort/malformed success/unnormalized failures remain unknown. Normalized rejected statuses and conservative409 refresh locking are explicit.

No request is automatically retried and no new UUID, version or bearer credential is minted. Free refresh uses only GET saved career, never POST loads. It validates ID/version/state, serializes reads against pending commands and other reads, invalidates old receipts on failure, and preserves recovery until the caller explicitly acknowledges the exact latest response after business reconciliation. Acknowledgement proves a deliberate client step, not whether a server operation committed.

Native cookie/origin/CSRF transport, real Laravel account/transaction/credit behavior, durable process-death recovery, controlled staging states and physical-device handling remain open. Multiple competing helper instances are outside its local gate; the future active session coordinator must own one instance. The preview stays read-only and does not instantiate the helper.
