# Native career-cycle C1 storage review

PASS for the corrected six-file storage/migration candidate. Independent QA checked six source hashes, eighteen dependency hashes and all nineteen compiled source files before/after an isolated exact-copy run. All103 focused checks pass. No unchanged compatibility suite was repeated.

Immutable match/receipt/ack identity, not a mutable retained-file checksum, pins the active pointer. The due→settled test proves pointer bytes stay unchanged. Stage, actual durable journal acknowledgement, retained witness and predecessor-CAS publication remain ordered; staged or caller-shaped acknowledgement values cannot earn publication. Legacy copy preserves old bytes. Lock paths do not publish a pointer while retaining a source-file lock.

Real files, two competing publication processes, a separately stale loser and five SIGKILL boundaries verify idempotent repair and retained history. Witness/pre-publication are deliberately one durable boundary rather than two distinct storage events. Scope/career/case checks, torn data, pending-family priority and active-source filtering pass.

QA requested one preacceptance strictness correction: raw publication-plan scope now uses exact keys/string/raw-integer validation. Rechecksummed decimal/exponent account ID regressions pass. The old code was not executed as a red probe; this is a source-review correction, not a claimed existing runtime defect or account bypass.

No unresolved finding in this bounded slice. Default filenames/budgets stay compatible. This adds no project/host/action/network or second-friendly decoder enablement. Fixtures are explicitly synthetic storage cycles; actual second-match, native UI/provider/Keychain, physical power loss/device protection and wider-game gates remain separate. Prior journey33/weekly59 and iOS module checks remain developer-attributed at their recorded pre-correction scope.

Evidence: [exact candidate](evidence/next-friendly019c1-candidate.json), [independent checks](evidence/next-friendly019c1-checks.json).
