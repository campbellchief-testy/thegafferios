# S2 proof-construction correction

Changes required to source checkpointaa4c9007a1171ad889aea28b2c729c5bc756c0140f612705214f02323274e512: internal static.native factories accept every authority field and bypass fileprivate constructors in LocalSQLiteStoreTypes.swift. A same-module caller can forge capture, opening witness, prepared commit and prepared load. This is a confirmed source issue, not a runtime exploit/accepted-state incident.

Approved minimal correction within existing eight paths: co-locate all four declarations with LocalSQLiteGameStore.swift; explicit fileprivate constructors suppress memberwise synthesis; remove all module-visible all-field factories (fileprivate same-file helper is acceptable). Immutable/read-only projections and proof comparison functions remain available as needed; Types keeps ordinary faults/read/uncertainty consumers. Do not widen selected-file visibility, introduce token framework or weaken raw decoder barriers.

After correction, source review and separately granted compile-negative tests from a different file prove each constructor/factory inaccessible. A positive read-only consumer must compile, and authentic captures/preflight preparations still drive actual Store operations. No test-only module factory that bypasses authority. Co-location itself is sufficient language boundary; independent tests substantiate it, not a generic access-control system.

Plan and ownership metadata updated; exact priorf5e0/1de8 archived. No source edits/runtime/compiler/PHP/Node/app/profile operations by Architect. No extra paths/schema or source activation permission beyond DM existing S2 ownership.
