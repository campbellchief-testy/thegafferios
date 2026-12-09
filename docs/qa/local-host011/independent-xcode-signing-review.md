# Independent Xcode simulator signing artifact audit

PASS for frozen artifact manifest `d8507d68a488449fc9103444e0da6aa63cdec4593ede686aacc6cd53304cb50d`. QA performed read-only inspection; the author build37203 exited0. No independent rebuild, installation, launch, UI or game action occurred.

The actual30-file bundle exactly matches the frozen inventory. All260 actor/copy source and build inputs and76 source/header hashes match the accepted composition candidate. Both actual74-entry SwiftFileLists and both compiled C objects match the selected75-source closure. All21 Web files, Info, game resources and RuleManifest remain byte-identical to the prior independent build. Rule binding remains `1d856f6dade20dd432d0ded51c514be2211d6df48cda45b19d807ddb02c920d4`; its payload digest was independently recomputed.

QA parsed the actual universal Mach-O sections directly. Launcher and preview library, in both arm64 and x86_64, contain XML `__entitlements` and DER `__ents_der` bytes identical to the actual generated Simulated.xcent files. Debug library has neither section. All5 generated entitlement inputs match their hashes. The ordinary xcent is empty; `codesign` displays its empty dictionary as `[Dict]`. That ordinary display alone does not establish the embedded simulator identity.

The generated simulated XML contains only `application-identifier: FAKETEAMID.uk.co.thegafferfootballgame.preview` and the source Apple Sign In `Default` declaration. Actual build packaging and4 linker commands, two per architecture, establish that Xcode injected the actual XML/DER files. Resolved signing settings enable allowed/required signing and base entitlement injection with identity `-` and Automatic style. No development Team, provisioning profile, manual entitlement override or provisioning-update flag is present. FAKETEAMID is Xcode simulator-generated metadata, not a real Apple Team or authorization claim.

`codesign --verify --deep --strict --verbose=2` exited0. The bundle has ad-hoc signing and no Team; all26 resource-seal SHA256 entries were independently verified. Legitimate relinking can move instructions when adding simulator sections, so raw instruction identity across these builds was not required or claimed.

Both prior artifacts remain hash-exact: original unsigned29 and manually full-ad-hoc30. Their two attributed -34018 launch failures remain historical evidence. This static result does not establish a startup or Keychain fix, real provider success, gameplay, physical-device provisioning or hardware protection.

Two initial QA harness assumptions failed: a guessed C-object filename, and expecting no output for an empty ordinary entitlement dictionary. Actual source/object is LocalProtectedOpen; actual empty display is `[Dict]`. Their original logs are preserved. Correcting only the QA harness produced the complete PASS; no source, artifact or signing change followed those assertions.

Adjacent evidence records exact hashes, actual sections, source closure and provenance. Raw workspace logs and hashes are preserved. Portable displays alias absolute workspace/source paths and remove trailing horizontal whitespace only. Root retains exclusive native UI control.
