# Paired native build and pending screen gate

Committed paired source `9faa741db80bd39b69d369251703247cebca6d78` built successfully with Xcode Beta, Debug simulator configuration, one build job and a local ad-hoc signature. No Team or capability setting changed. The installer verified the executable and all 21 bundled web assets against the built fingerprints before and after installation, then launched the app on the existing iOS26.5 simulator (`79293331-1330-4E22-B237-2F1BDE7312C5`). The [record](evidence/next-friendly019-paired-build-screen-gate.json) preserves the build/installation metadata and artifact hashes.

The new app uses fresh isolated fixture port18817 at backend `13be5b8`. Its initial server snapshot has no registered native account or career. No sign-in, Load, match or decision screen action has been attempted on this paired build.

The subsequent CUA Device Hub call reported that the Mac was locked and automatic unlock could not unlock it. A manual-unlock question is pending; no further CUA calls were made while waiting. The two-friendly watched journey and completed-outcome restart remain open for this installed target. The earlier actual first-cycle Office display belonged to source733 and is readiness evidence only.

The independent controlled signed-native 87-check proof reaches version10/499 through real HTTP with memory-only credentials, while client browser tests use a mocked bridge. Neither replaces the installed-target screen check. The fresh UI fixture is kept ready, and the older first-cycle fixture remains preserved. This record establishes a successful build and verified installation, not native screen acceptance.
