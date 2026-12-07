# ADR 0004 — Under-18 recruitment

## Decision

Players younger than 18 cannot be bought through the open transfer market. The managed club recruits them only through the bounded annual youth/trialist intake, with no transfer fee and with the youth and senior squad capacity checks applied atomically.

At 18 they become eligible for the ordinary transfer market and its valuation, budget, cooldown and same-window rules. Existing academy players remain registered to their current club and may develop normally.

## Reason

This keeps the fictional game's youth system legible, prevents bulk acquisition and resale of generated minors, and supplies a clear anti-farming boundary without modelling real-world child-transfer regulations. The rule is enforced by the authoritative PHP economy service; hiding players in the browser is not the security boundary.

## Consequences

- Youth intakes are limited to one deterministic batch per season.
- The managed club may register at most six under-18 players and 25 senior/youth players in total.
- Unsigned trialists expire when the next annual intake replaces the batch.
- Under-18 players are excluded from market read models and rejected by transfer commands.
