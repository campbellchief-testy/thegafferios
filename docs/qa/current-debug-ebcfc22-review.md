# Current Debug target — unconfigured baseline only

The coordinator built source ebcfc22 in Debug with one Xcode job/no signing, installed it on the controlled iOS 26.5 simulator and observed the actual green unconfigured game plus native connection sheet opening/closing. The sheet correctly showed no configured server and no credential fields. [Coordinator build/install/baseline record](evidence/current-debug-ebcfc22-coordinator.json).

Independent QA verified the built executable SHA256 6eabfa6721f7c126b56ddc10f76763681660e3cd4e6b8852a017388b70b1f158, all 21 bundled Web assets, plist SDK 27/minimum 17/bundle ID and committed inspection host source 29a1e4ed. Installed-file/executable/asset verification remains attributed to the coordinator; QA did not independently read the installed container. These are the recorded artifact identities, not a complete loaded-image audit. [Independent artifact verification](evidence/current-debug-ebcfc22-independent-verification.json).

This is a current-build default baseline, distinct from the older preview's manual/replay observations. No sign-in, actual Keychain, owned library or connected-career pass is claimed. Safari developer features were off and setting approval was pending; Inspector attachment/query/font/viewport metrics remain open. No old manual-search, focus, pitch/control or pause result is promoted to this candidate.
