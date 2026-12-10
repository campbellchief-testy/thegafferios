# Apple identity admission 079

The native app treats the opaque Apple credential subject as the account identity. It has no email, password, server-token or web-session fallback.

The closed admission table separates cached profile restoration from interactive Apple authorization. A returning ready account is inspected and opened without a grant. Only an interactively authorized subject with no claim and two empty fixed storage namespaces may call the existing original `initializeFresh` path. An interrupted native original initialization resumes that same operation. Missing current-profile evidence, legacy data, switching state, copied or nonempty unclaimed bytes, and incompatible or corrupt state remain visibly blocked and byte-preserving.

Sign-out and credential revocation remove access by committing the native marker tombstone and releasing the in-memory composition. They do not delete careers, retained archives, credits, ledger entries or the account claim. Existing archive-safe career retirement and the retained-archive full-deletion block are unchanged.

Source and unit validation use pure admission fixtures and disposable POSIX-backed stores only. They never invoke live Apple authorization, Keychain, official profile paths, migration, adoption or deletion.
