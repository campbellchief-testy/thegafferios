# Career setup049

Production source authored; not compiled or executed. No tests, runner, oracle, PHP comparison, engine, factory, account, storage or profile action is part of this slice. The module remains unselected; controller/host integration is separate.

`LocalCareerSetup.project(bundle:GameDataBundle,catalogue:LocalCountryCatalogue) throws -> LocalJSONValue` accepts the actual validated injected resources and returns the source DATA object `{countries,leagues}` without a transport envelope or fabricated version. Countries retain actual catalogue order and each country's complete `jsonValue`; device Locale ordering is never consulted.

League order is explicitly Euro Super League → Premier League → Championship → League One → League Two. This differs from the world factory's division order. Every league preserves the original source club-array order and name; country is Europe for Euro Super League and England otherwise. For each source club, the first eleven squad rows' integer `maximum_ability` values are summed with checked arithmetic and divided by the actual count, truncating toward zero. The existing `LocalWorldClubRules.reputation(sourceName,division,index+1,strength)` computes the result directly. No squad sorting, strength clamp, admin/display name or reputation override, factory initialization, global rank, default ability or duplicate reputation formula is used.

Malformed reached bundle/squad shapes and empty squads fail typed; unsupported noninteger ability/name shapes and arithmetic overflow fail explicitly rather than trapping or manufacturing an outcome. All inputs are immutable value parameters. Validated GameDataBundle and LocalCountryCatalogue retain their existing resource/hash admission policies unchanged.

Semantic reference is the read computation in PHP CareerSetupController at immutable `3bb0dc5576841afe3cd68cf4910514b552dc1c67`, SHA256 `072bfeec35a56b588f99263afb696a1fe3f28b9d2acaaab0aac82166825c3631`; no PHP code was executed. Existing SnapshotAssembler.library/factory projections are distinct and are not substituted for this endpoint's original-name/reputation output.

Current acceptance is proportional production-source review and commit. Unit porting/execution is deferred by the implementation-first instruction; PHP equivalence requires explicit product-owner approval later. The accepted047 artifact remains its historical snapshot: a later separate explicit input-list/generated identity refresh must add this one production Swift input after source acceptance. No existing identity or claim is restamped here.
