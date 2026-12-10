# Frontend 073–075 independent QA blocker

Accepted base `8d840def89f8391440dfbee863ffc92733d1c7e1`; QA authoring `a222d6b`; production unchanged.

The corrected pinned run is retained at `/var/folders/q5/kp5zdvh94c1by1q99n654kp80000gn/T/gaffer-backend-frontend075-build.c67doj`. Protected C compilation exited 0. Swift compilation exited 1, so runtime and posthash were not started. `LocalBackendFrontendRequest.swift` lines 129–130 attempt `d["accept"]?.bool` and `d["consideringMoves"]?.bool`; `LocalJSONValue` exposes `bool` as an enum case, not an instance property. This accepted production source therefore does not compile in the pinned production closure. Independent QA did not correct or retry production.

The first QA-runner attempt is retained at `.../gaffer-backend-frontend075-build.6l9XgU`; it omitted the production array after a shell variable collision and also exposed QA optional-unwrapping errors. Those QA-only issues were corrected before the production blocker above.

Focused client checks passed: employment073, stadium074, live075 and current V2; 4 files, 30 tests, exit 0, 912 ms. V2 still uses the explicitly labelled historical fixture adaptation and is not fresh native runtime evidence.

No claim is made for genuine dismissal/reappointment runtime, stadium TASK-051 closure, or native real-time clock authority. No PHP, live profile, Keychain, migration, WK/device, wallet500, network or user data was used.
