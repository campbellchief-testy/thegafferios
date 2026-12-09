# Reproduce disposable SQLite saved-row checks

From the checkout root, run:

```sh
DEVELOPER_DIR=/path/to/Xcode.app/Contents/Developer bash docs/qa/local-sqlite-s2/tools/run-persisted-store-checks.sh
```

If omitted, `DEVELOPER_DIR` resolves through `xcode-select`. A full Xcode installation and Apple Silicon macOS are required by the tested compiler target. The runner accepts no arguments or database path. It compiles 72 normal production Swift files plus the QA entry point, with no test seams, using an owned temporary module cache.

The Swift source is byte-identical to the independently executed harness pinned in [the evidence](../independent-evidence.json). The runner differs only in checkout-relative source resolution, developer-directory selection and rejecting arguments. `matrix.json` records the original 36 cases/104 assertions; the portable verification run also passed 36 cases/104 assertions with empty stderr, recorded separately in `execution-provenance.json`.

All data is newly generated in private temporary directories. Claims use an injected in-memory provider. Bound test-only SQLite writes create invalid saved-row fixtures; raw handles close before the Store reopens. Each negative compares logical rows, the prior claim and claim-write count against the baseline after fixture preparation. Four legitimate controls cover healthy reads, direct-successor repair, initializing-genesis repair and an unstaged pending candidate returning nil.

This is a QA tool, not a production SQL interface, migration or recovery utility for user saves. It never accepts an existing profile path or instantiates Keychain. It proves no device protection, physical power-loss behavior, selected adoption, full gameplay or phone-performance claim. Original pre-correction traces and the corrected affected checks remain attributed in [the review](../independent-review.md).
