#!/usr/bin/env python3
"""Export reviewed native success envelopes; never construct a successful game."""
import argparse
import hashlib
import json
from pathlib import Path


def sha(data):
    return hashlib.sha256(data).hexdigest()


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"), ensure_ascii=False, allow_nan=False).encode()


def check(condition, message):
    if not condition:
        raise ValueError(message)


def extract(args):
    raw = args.capture.read_bytes()
    check(sha(raw) == args.capture_sha256, "capture SHA256 mismatch")
    capture = json.loads(raw)
    check(set(capture) == {"schema_version", "producer", "cases"} and capture["schema_version"] == 1, "unsupported capture schema")
    producer = capture["producer"]
    check(producer["mode"] == "default-combined", "complete default-combined run required")
    check(producer["source_revision"] == args.source_revision, "source revision mismatch")
    source_root = args.source_root.resolve()
    pins = producer["source_pins"]
    check(isinstance(pins, dict) and bool(pins), "missing source pins")
    for name, expected in pins.items():
        path = (source_root / name).resolve()
        check(not Path(name).is_absolute() and path.is_relative_to(source_root), "nonportable source pin")
        check(sha(path.read_bytes()) == expected, "source pin mismatch: " + name)
    cases = capture["cases"]
    check(isinstance(cases, list), "missing stages")
    field_sets = {
        "library": {"schemaVersion", "accountRevision", "nativeAccountEpoch", "viewEpoch", "draftScope", "credits", "careers", "currentCareerID", "pendingAction", "setup", "capabilities"},
        "snapshot": {"schemaVersion", "accountRevision", "careerBlobRevision", "nativeAccountEpoch", "viewEpoch", "draftScope", "career", "credits", "football", "economy", "living", "selection", "presentation", "weekly", "continuation", "capabilities", "pendingAction"},
        "advice": {"schemaVersion", "accountRevision", "careerBlobRevision", "nativeAccountEpoch", "viewEpoch", "draftScope", "careerID", "selection"},
    }
    by_id, hashes = {}, {}
    for case in cases:
        check(set(case) == {"id", "reply"} and isinstance(case["id"], str), "unexpected stage fields")
        check(case["id"] not in hashes, "duplicate stage")
        reply = case["reply"]
        if reply.get("kind") == "outcomeUnknown":
            check(set(reply) == {"kind", "error"} and reply["error"] == {"code": "persistenceUnknown", "disposition": "outcomeUnknown"}, "unsupported actual failure envelope")
            hashes[case["id"]] = sha(canonical(reply))
            continue
        check(set(reply) == {"kind", "value"} and reply["kind"] in {"library", "snapshot", "advice"}, "not a production wire envelope")
        value = reply["value"]
        check(isinstance(value, dict) and set(value) == field_sets[reply["kind"]] and value.get("schemaVersion") == 1, "unsupported public value fields")
        check(not {"world", "seed", "operationUUID", "accountKey", "claim", "credential", "rawInput"} & set(value), "private native material")
        by_id[case["id"]] = value
        hashes[case["id"]] = sha(canonical(reply))
    required = {"empty-library-and-setup", "created-career", "opening-offers-kept-open", "native-team-advice", "full-first-friendly-presentation", "weekly-accounts-presentation", "weekly-ack-required-choices", "office-free-restart", "post-load-free-reconciliation"} | set(args.require_stage)
    check(required <= set(by_id), "missing required stages: " + str(sorted(required - set(by_id))))
    requests = {}
    chain = [("opening-offers-kept-open", "created-career", "keepLocalOffersOpen"), ("full-first-friendly-presentation", "opening-offers-kept-open", "playLocalFirstFriendly"), ("weekly-accounts-presentation", "full-first-friendly-presentation", "processLocalWeekly"), ("weekly-ack-required-choices", "weekly-accounts-presentation", "acknowledgeLocalWeekly")]
    for stage, previous, action in chain:
        before, after = by_id[previous], by_id[stage]
        check(all(before[key] == after[key] for key in ("nativeAccountEpoch", "viewEpoch", "draftScope")), "context changed within action chain")
        requests[stage] = {"action": action, "careerID": before["career"]["id"], "expectedAccountRevision": before["accountRevision"]}
    advice = by_id["native-team-advice"]
    requests["native-team-advice"] = {"action": "localTeamAdvice", "careerID": advice["careerID"], "expectedAccountRevision": advice["accountRevision"], "formation": advice["selection"]["formation"]}
    requests["full-first-friendly-presentation"].update(selection=advice["selection"], playbackMode="full")
    previous = by_id["weekly-ack-required-choices"]
    for case in cases:
        if not case["id"].startswith("generated-required-choice-"):
            continue
        after = case["reply"]["value"]
        check(all(previous[key] == after[key] for key in ("nativeAccountEpoch", "viewEpoch", "draftScope")), "choice context changed")
        request = {"careerID": previous["career"]["id"], "expectedAccountRevision": previous["accountRevision"]}
        expired = next((player for player in previous["economy"]["squad_contracts"] if player["is_owned"] and player["age"] >= 18 and player["contract"]["games_remaining"] == 0), None)
        trialist = next((player for player in previous["living"]["youth"]["trialists"] if player["review_pending"] is True), None)
        if expired:
            check(previous["capabilities"]["releaseExpiredPlayer"], "actual expired release capability absent")
            request.update(action="releaseLocalExpiredPlayer", selectionKey=expired["selection_key"])
        elif trialist:
            check(previous["capabilities"]["releaseTrialist"], "actual trial release capability absent")
            request.update(action="releaseLocalTrialist", trialistKey=trialist["trialist_key"])
        else:
            check(previous["capabilities"]["keepOffersOpen"], "unobserved generated choice request")
            request.update(action="keepLocalOffersOpen")
        requests[case["id"]] = request
        previous = after
    before_load = by_id["paid-load-origin-current-library"]
    requests["actual-uncertain-paid-load"] = {"action": "loadLocalCareer", "ownedCareerID": before_load["currentCareerID"], "expectedAccountRevision": before_load["accountRevision"]}
    before_save = by_id["post-load-free-reconciliation"]
    requests["actual-uncertain-staged-save"] = {"action": "saveLocalCareer", "careerID": before_save["career"]["id"], "expectedAccountRevision": before_save["accountRevision"]}
    for pending_id, result_id in [("original-save-pending-library", "fresh-controller-original-save-recovered"), ("original-create-pending-library", "original-create-explicit-recovery")]:
        pending, result = by_id[pending_id], by_id[result_id]
        check(all(pending[key] == result[key] for key in ("nativeAccountEpoch", "viewEpoch", "draftScope")), "pending recovery context changed")
        requests[result_id] = {"action": "finishLocalPendingAction", "expectedAccountRevision": pending["accountRevision"]}
    fixture = {"schema_version": 1, "producer": producer, "cases": cases, "semantic_requests": requests}
    payload = canonical(fixture) + b"\n"
    groups = {}
    for case in cases:
        value = case["reply"].get("value")
        if value is not None:
            key = value["nativeAccountEpoch"] + "|" + value["viewEpoch"]
            groups.setdefault(key, []).append(case["id"])
    provenance = {"context_groups": list(groups.values()), "raw_envelopes": len(cases), "schema_version": 1, "capture_label": args.capture.name, "capture_sha256": sha(raw), "fixture_sha256": sha(payload), "source_revision": args.source_revision, "source_pins": pins, "envelope_canonical_sha256": hashes, "request_evidence": "Transparent public requests from captured selection/revisions and pinned native typed call sites, not observed JS resolver/WK bridge execution.", "adaptations": ["Add semantic request metadata; preserve every actual envelope unchanged. No trimming or epoch restamping."], "open": ["JS create resolver and actual option association", "unobserved compact/choice/fault variants", "native host/UI acceptance"]}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_bytes(payload)
    args.provenance.write_bytes(canonical(provenance) + b"\n")
    print("Exported", len(cases), "actual envelopes; SHA256", sha(payload))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--capture", type=Path, required=True)
    parser.add_argument("--capture-sha256", required=True)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--source-revision", required=True)
    parser.add_argument("--require-stage", action="append", default=[])
    parser.add_argument("--output", type=Path, default=Path(__file__).with_name("local-controller-public.json"))
    parser.add_argument("--provenance", type=Path, default=Path(__file__).with_name("local-controller-public.provenance.json"))
    args = parser.parse_args()
    try:
        extract(args)
    except (OSError, ValueError, KeyError, TypeError) as error:
        parser.exit(1, "Refused native fixture: " + str(error) + "\n")


if __name__ == "__main__":
    main()
