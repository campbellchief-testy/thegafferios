# Recovered match-engine source artefacts

This directory contains clean-room material used to implement the reconstructed
Two Nil match engine. Fidelity labels in `MATCH_ENGINE_FULL_SPEC.md` remain
authoritative: implementation scaffolding must not promote strongly identified
or completion-profile behaviour to executable-exact behaviour.

## Present

- `MATCH_ENGINE_FULL_SPEC.md` — implementation and fidelity contract.
- `match_engine_reference.py` — executable reference for recovered lookup,
  strength, live-record, dispatcher, clock-phase and score operations.

## Required before lookup-table conformance is complete

- `match_role_action_map.csv` — exact 14 by 22 role/action mapping.
- `match_attribute_patterns.csv` — raw attribute-pattern table, including its
  leading value and blank variant row zero.

`LegacyLookupTables` validates the recovered table dimensions and indexing, but
the 308 and 352 value-by-value conformance tests cannot be added until these two
exports are available. Values must not be inferred or generated as substitutes.

## Additional evidence named by the full specification

- `MATCH_ENGINE_CORE_LOOP.md`
- `MATCH_ENGINE_EVENT_MODEL.md`
- `MATCH_ENGINE_PLAYER_INPUTS.md`
- `PLAYER_DEVELOPMENT_SPEC.md`
- `match_engine_segment4.asm`

These are supporting archaeological evidence rather than runtime dependencies.
