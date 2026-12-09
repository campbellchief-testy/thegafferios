# Independent signed simulator artifact review

PASS for the completed read-only artifact audit of signed manifest `2a4d9d585fc8c3bb84e321787a80772accdf8b863e5e9690651ab1b273c9b7dd`. This packet packages existing evidence; it adds no tests or runtime actions.

The original29-file independent build remains unchanged. The staged30-file signed bundle matches every declared size and SHA256. Only the launcher signature and added `_CodeSignature/CodeResources` differ; the other28 files, including debug/preview libraries, Web, rules, data and Info, are byte-identical. All260 source/build inputs match both the source actor and independent build copy.

`codesign --verify --deep --strict --verbose=2` exited0. Display checks identify the actual application identifier, ad-hoc signing, no Team and no entitlements, Info24 bound and26 sealed resources. QA directly verified all26 resource SHA256 entries. These are simulator artifact facts, not Apple provisioning or hardware protection acceptance.

Both x86_64 and arm64 slices of all3 Mach-O files have identical raw `__TEXT,__text` bytes before and after signing. Both preview sections are valid and empty. The manifest uses a different hash representation: UTF-8 newline-joined `otool -arch ARCH -s __TEXT __text` output lines after the first2, without a terminal newline. All6 textual hashes also match both artifacts. Evidence records both conventions.

The initial QA comparison incorrectly compared raw-byte hashes against textual hashes and failed. Its original log is preserved. Resolving that harness assertion required no source, artifact, signature or manifest change. The owner also recorded an earlier helper assumption that preview sections must be nonempty; the observed sections are empty in both artifacts. Neither is a production failure.

Before signing, owner diagnostics attributed Securityd status -34018 to the launched unsigned application PID94648; the SDK identifies this as `errSecMissingEntitlement`. This is retained diagnostic attribution, not an independent QA reproduction or proof that signing fixes the runtime error. Signed-runtime efficacy remains outside this audit.

No independent initial-screen screenshot or accessibility state was captured. The historical Simulator-name lookup failed, and DeviceHub selection stalled329.5s before abort. DM subsequently confirmed the Mac was locked. No buttons, gameplay actions, installation or launch were performed by this QA audit, and no manual takeover remains pending. Root retains exclusive control of the renewed native UI work.

The adjacent JSON includes exact bundle/source evidence and raw-workspace evidence hashes; the adjacent log preserves the failed assertion and completed checks. Raw workspace logs remain unchanged. Portable displays alias absolute workspace paths and remove trailing horizontal whitespace only; no command, value or outcome is changed. The original evidence manifest remains `8de9617397a6b9ffaac8bf63f6139e6ebf986821778997279671e0fd72d58253`.

No runtime efficacy, gameplay, Apple Keychain/provider, real-device or hardware-protection acceptance is claimed.
