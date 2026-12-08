# Second friendly: controlled HTTP journey

The normal signed FIX-J02 HTTP journey passed 49 existing checks and 49 next-cycle checks against isolated backend `13be5b88c68508971955ac5f4587f9fe91d30168`. A synthetic Apple provider exercises real session cookies and CSRF; an existing read-only controlled selection helper supplies the XI. This does not validate native selection or screens.

The first match, weekly accounts, rejected and accepted contract offers and retained trial reach saved version 7. Explicit second-match attempts at versions 3, 4, 5 and 6 reject with 409 without changing tracked state. At 7, the second friendly is played away against Anderlecht and finishes 0–2, creating match receipt 8. Explicit weekly settlement 9 advances the market tick 1→2 with one balanced income/wages/cost chain. A zero-remaining trialist requires an explicit academy signing 10. The account retains 499 credits after exactly one 500 grant and one paid load.

All first-cycle receipts and the compact summary remain unchanged. Second-cycle receipt and summary reads remain unchanged after the academy decision. Deliberate POST probes with the original completed nonces return 409 `operation_completed` with receipt paths and no tracked mutation. They test duplicate safety, not automatic retry.

The [compact evidence](evidence/next-friendly019-http-journey.json) records actual receipts, both check lists, source pins and hashes of the full local 73 MB artifact. Failed coordinator-proof attempts 001 and 002 were public-model assertion mistakes; no backend runtime change was needed. The full reports, frames and public projections remain in workspace `work/next-friendly019-http-003/backend.json` for independent review.

Reproduce from the iOS checkout with an isolated, clean backend checkout at the pinned revision, physical exact-lock dependencies and frontend build:

```sh
PYTHONDONTWRITEBYTECODE=1 python3 app/tools/test_next_friendly_http.py --backend /path/to/isolated/thegafferweb --evidence /tmp/new-next-friendly-evidence --port 18814
```

Use a fresh evidence directory and free loopback port. The tool rejects the original web checkout and checks Composer resolution and source hashes. No native bridge, simulator, MySQL, physical device, socket-loss, reinstall or live Apple acceptance is inferred.
