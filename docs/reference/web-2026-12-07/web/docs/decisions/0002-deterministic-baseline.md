# ADR 0002 — Deterministic web baseline

**Status:** Accepted for Phase 0  
**Date:** 2026-10-18  

## Decision

- Initial game-data version: `web-1`.
- Initial web save-schema version: `1`.
- Phase 0 random generator: unsigned 32-bit `xorshift32` with explicit non-zero seed and wraparound after every step.
- Money is stored as signed integer minor units.
- Probabilities and percentage-like rules use integer basis points where 10,000 equals 100%.
- Simulation code receives game time and RNG state explicitly; it does not read wall-clock time or use an unseeded random source.
- Canonical fixture JSON is UTF-8, has recursively sorted object keys, two-space indentation and one trailing newline.

The Phase 0 fixture is generated into `web/fixtures/phase0/baseline.json` by `web/tools/generate_phase0_fixtures.py`. It contains representative world, club, player, calendar, finance, match, RNG and timeline state. Two consecutive generations must have the same SHA-256.

## Authoritative Next references

The separate `thegaffernext` repository remains design/reference evidence. Initial web ports should derive golden cases from:

- `data/source/world.json`
- `tools/phase2_calendar.py`
- `tools/phase2_league.py`
- `tools/phase2_cups.py`
- `tools/phase2_settlement.py`
- `tools/phase3_match.py`
- `tools/phase4_*.py`
- `tools/phase5_*.py`
- `tools/phase6_development.py`
- `tools/phase7_*.py`
- `tools/phase8_stadium.py`
- `tools/phase9_match.py`
- `tools/phase10_save.py`

The web specification supersedes hardware-specific constraints and any explicitly documented product difference. A fixture copied from the Next reference becomes authoritative for the web only after it is checked into `thegafferweb` with a fixture version.

Initial intentional differences are:

- Browser/PHP/MySQL architecture instead of NextBASIC, banked memory and Z80N helpers.
- Email accounts, administrator approval, per-user saves, credits and commerce.
- Continuous 22-player full-match presentation driven by an authoritative server timeline.
- Responsive semantic UI alongside the retro presentation language.
- MySQL snapshot generations and checksums instead of SD-card bank images.
- VPS deployment below `/game/` instead of physical/emulated Spectrum Next packaging.

## Consequences

The PHP engine and TypeScript presentation share data contracts and fixtures, not implementation code. The browser may validate and render the authoritative timeline but never advances RNG or calculates a result.
