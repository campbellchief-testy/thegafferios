# Fourth HTTP proof nested-type correction

PASS for the corrected three-file source gate. Independent six pure controls passed in8ms, including the original two alias probes now rejected. Source hashes, AST and protected earlier proof bytes remain exact.

During001 audit, QA reproduced that the old helper compared nestedTrue/1 and1.0/1 as equal in historical dict/list values. Recursive strict comparison now checks every JSON node type, exact keys/list lengths and scalar equality. This is a proof-oracle defect, not an observed product/history failure. The valid normal-shape001 run is retained; final acceptance waits a fresh002 run on corrected source.

Independent001 positive data audit recomputed canonical/action/report/ledger identities and logical original-call counts; its fourth was479frames/28actions, SpartaPrague3–2, final14/499. Those values are distinct from third fixtures. Private seven-row-hash nonmutation gates were executed source assertions; the raw report does not contain every before/afterpair, so no independent pair recomputation is claimed.

No product/backend/protected-tool changes or native/UI/Keychain/provider/device/process/MySQL acceptance. See [correction evidence](evidence/fourth-friendly022-http-oracle-correction.json).
