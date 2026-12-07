# FOCUS011 — Debug inspection prerequisite review

**Bounded source PASS.** Independent QA verified both frozen hashes and the exact three-line Swift change: the public isInspectable setter occurs once, inside DEBUG, immediately after WebView creation. The project defines DEBUG for its Debug configuration; normal Release leaves the SDK default unchanged. The installed public header documents default NO and availability from iOS16.4/macOS13.3, below the project's17/14 targets. [Exact source review](evidence/focus011-inspection-source-review.json).

The documentation's read-only metric expression targets the actual manual input/return control and reads only query/style/bounds/viewport data; it invokes no native bridge, cookie, credential or storage access. It correctly labels the small-font estimate as source inference and separates programmatic input from a real keyboard test. No CSS, viewport, search engine, bridge method or write permission changes are included.

The developer's four serial Debug/Release Mac/iOS host source checks passed and remain attributed to that actor; QA did not repeat broad or compiler checks for this guarded setter. Actual Inspector attachment, reliable query entry and native viewport metrics require the fresh committed Debug build. Search/focus cause, any correction, Release runtime behavior and connected-career/security acceptance remain open.
