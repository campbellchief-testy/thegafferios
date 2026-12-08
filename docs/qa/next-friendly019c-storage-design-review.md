# Next-friendly019C storage design review

PASS for C1 storage/migration design only, at the pinned corrected proposal hash. No build or test was run.

The review caught a mutable-checksum pin in the initial pointer table. The corrected pointer binds immutable source UUID, intent digest, completed receipt/report identity, match result version and actual match acknowledgement revision. Its own revision fences predecessor CAS. Later due→settled or weekly-witness updates must not rewrite or invalidate it; retained files independently validate their own checksums and pinned identity.

C1 must prove witnessed-only legacy import, unchanged historical bytes, source-keyed retention, exact-case UUID/account/career isolation, write-ahead stage→actual ack→witness→pointer ordering and crash-safe exact repair. Stale predecessor or conflicting pointers fail closed; staged-only records do not earn authority. No old source is removed before new publication.

Pending-family status, active-source Decision filtering, native-only next action and actual host/broker/client enablement remain separate implementations and tests. This design approval enables only the bounded storage/migration slice, not a second match, new route or runtime acceptance.

[Exact findings and required checks](evidence/next-friendly019c-storage-design-review.json).
