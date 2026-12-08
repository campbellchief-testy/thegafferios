# Actual local season selection

`LocalSeasonSelection.selection(world:inout LocalWorldState,clubKey:Int)` ports source SeasonEngine126–290 at3bb0dc5. It returns the exact six source fields. Existing local formation/suitability, international duty, tactics, wage/attributes and contract clock rules are reused. No report fixture, API or supplied XI stands in for selection.

Eligibility preserves source registered-defaulttrue/reserve/injury/suspension/callup handling. XI sorts suitability, ability and player key; bench retains original eligible squad order. Human insufficient squads reject without mutation. Only AI insufficient squads generate missing roles through the exact bitmask strict-score/insertion-order algorithm, appending real complete emergency academy players with globally allocated keys.

Run `app/apple/test-native-local-season-selection.sh`. Set GAFFER_LIVING_ORACLE to the reviewed actual PHP fixture while the separate capture slice is awaiting integration. Tests generate fresh Swift WorldFactory worlds, apply only declared source input mutations, bind pre-world hashes, then compare complete selection and complete world/array/scalar types against actual PHP, including every appended emergency field. No fixture expected output is a production engine input.

This slice does not implement a friendly coordinator, living/economy weekly rules, local persistence/credit effects, season progression or UI. Those remain integration gates; the current kernel now can be supplied a genuinely generated local selection rather than a predetermined fixture XI.

Developer actual run: 1,381,180 checks passed across eight actual PHP scenarios and thirteen complete emergency-player rows, using exact living005 fixture SHA256 `0db933be2f125ec494ecb16a466fed94e4d341bc16b311c1f9877b80412b0a51`. Every source selection, world scalar/array/object and canonical hash matched; human rejection preserved input. No expected value normalization or source-rule correction was required.

The initial compiler could not write its default clang ModuleCache under the filesystem sandbox (including after a scoped cache grant). The runner now places that generated cache inside its own temporary directory and deletes it at exit. The completed run passed with that runner. Independent parity review, application integration and device/UI evidence remain separate gates.
