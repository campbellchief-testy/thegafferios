# Managed frontend064 independent affected QA

The accepted native source at `986ad89a9b02c1a39bcafd875cffb4fea370f431` compiled, linked and passed the focused managed frontend suite: 6 cases, 145 assertions, exit 0, empty runtime stderr and exact post-execution input hashes. The genuine public capture contains 10 Controller stages and 47 losslessly content-addressed fragments. It is 25,583,647 bytes, below the unchanged 32 MiB cap, with SHA-256 `93208abe0ad6b289d5c79a4a0d2d5ac7c97f4408c11e213e71c962b1f726407b`.

Chronology is retained. The first corrected run completed native gameplay but used an export outside physical `NSTemporaryDirectory()` and stopped at the fixed path guard. The next compliant run completed the Controller flow but stopped at the 32 MiB repeated-envelope limit. The bounded QA transport was then changed to content-address repeated exact top-level native values, with collision equality and full native round-trip assertions; it does not trim or synthesize game fields. The final native run passed and published the two fixtures committed with this evidence.

Focused client execution found one bounded production UX defect: invalid managed-XI caller input leaked `projectionUnavailable/readUnavailable` from a projection decoder. Candidate `ce87d58574ed220ee408f70064af80c61b64a903` maps that boundary to `invalidSelection/rejectedBeforeAcceptance` before bridge dispatch. Its focused TypeScript suite passed 16/16. The coherent final Playwright run passed 5/5 in 11.7 seconds using the actual PlayerGame/CSS/Retro renderer and the genuine native fixture.

Client test corrections were limited to the lossless fixture inflate helper, synchronous caller-input assertion, actual accessibility roles/UI labels, the shared shell's fail-closed Save Room state, and a 90-second budget for the large genuine capture. The final full browser packet did not need that budget in practice: its main flow completed in 3.0 seconds.

The external `node_modules` tree was used through a temporary symlink only. Its `package-lock.json` SHA-256 exactly matched the repository lock at `72ba84a443ac958c19e458ec14115dfe59cf7f1b230c2aba655423a33b59d59f`; the symlink and generated caches were removed before commit.

This proves the bounded native Controller/client/browser phase on disposable temporary data. It does not prove real WK scene/process lifecycle, selected-host restart, physical device, production Keychain/profile/adoption, complete frontend product coverage, PHP equivalence, another wallet500 run or release acceptance.
