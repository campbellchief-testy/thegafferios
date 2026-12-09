#!/usr/bin/env python3
"""Export actual R4 --next-flow partitions without altering public envelopes."""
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


def context(value):
    return (value["nativeAccountEpoch"], value["viewEpoch"], value["draftScope"])


def extract(args):
    check(len(args.capture) == len(args.capture_sha256), "one reviewed hash per actual partition required")
    source_root = args.source_root.resolve()
    cases, parts, producer, hashes = [], [], None, {}
    fields = {
        "library": {"schemaVersion", "accountRevision", "nativeAccountEpoch", "viewEpoch", "draftScope", "credits", "careers", "currentCareerID", "pendingAction", "setup", "capabilities"},
        "snapshot": {"schemaVersion", "accountRevision", "careerBlobRevision", "nativeAccountEpoch", "viewEpoch", "draftScope", "career", "credits", "football", "economy", "living", "selection", "presentation", "weekly", "continuation", "capabilities", "pendingAction"},
        "advice": {"schemaVersion", "accountRevision", "careerBlobRevision", "nativeAccountEpoch", "viewEpoch", "draftScope", "careerID", "selection"},
    }
    caps = {"teamAdvice", "playFirstFriendly", "playNextFriendly", "processWeekly", "acknowledgeWeekly", "renewExpiredPlayer", "releaseExpiredPlayer", "signTrialist", "retainTrialist", "releaseTrialist", "keepOffersOpen", "currentSave", "finishPending", "namedSaveSlots", "deleteCareer"}
    for path, expected in zip(args.capture, args.capture_sha256):
        raw = path.read_bytes()
        check(sha(raw) == expected, "capture hash mismatch: " + path.name)
        data = json.loads(raw)
        check(set(data) == {"schema_version", "producer", "cases"} and data["schema_version"] == 1, "unsupported actual capture")
        item = data["producer"]
        check(item["mode"] in {"next-friendly012-round1", "next-friendly012-round2", "next-friendly012-round3", "next-friendly012-round4", "next-friendly012-pending-next"}, "actual next-flow partition required")
        check(item["source_revision"] == args.source_revision, "source revision mismatch")
        if producer is None:
            producer = item
        check({k: v for k, v in item.items() if k != "mode"} == {k: v for k, v in producer.items() if k != "mode"}, "mixed native source/resource identity")
        for name, digest in item["source_pins"].items():
            pinned = (source_root / name).resolve()
            check(not Path(name).is_absolute() and pinned.is_relative_to(source_root), "nonportable source pin")
            check(sha(pinned.read_bytes()) == digest, "source pin mismatch: " + name)
        parts.append({"label": path.name, "sha256": expected, "producer": item, "stage_ids": [case["id"] for case in data["cases"]]})
        for case in data["cases"]:
            check(set(case) == {"id", "reply"} and case["id"] not in hashes, "duplicate/malformed actual stage")
            reply = case["reply"]
            if reply["kind"] == "outcomeUnknown":
                check(reply == {"kind": "outcomeUnknown", "error": {"code": "persistenceUnknown", "disposition": "outcomeUnknown"}}, "unsupported actual uncertainty")
            else:
                value = reply["value"]
                check(set(reply) == {"kind", "value"} and set(value) == fields[reply["kind"]] and value["schemaVersion"] == 1, "unsupported public envelope")
                if reply["kind"] == "snapshot":
                    check(set(value["capabilities"]) == caps and all(isinstance(v, bool) for v in value["capabilities"].values()), "real R4 cap15 required; no old-body normalization")
            hashes[case["id"]] = sha(canonical(reply))
            cases.append(case)
    by_id = {case["id"]: case["reply"] for case in cases}
    def value(name):
        check(name in by_id and "value" in by_id[name], "missing actual stage: " + name)
        return by_id[name]["value"]
    requests = {}
    def command(result, before, action, **extra):
        old, new = value(before), by_id[result]
        if "value" in new:
            check(context(old) == context(new["value"]), "cross-context request mapping: " + result)
        requests[result] = {"action": action, "expectedAccountRevision": old["accountRevision"], **extra}
        if action not in {"loadLocalCareer", "finishLocalPendingAction"}:
            requests[result]["careerID"] = old["career"]["id"]
    command("opening-offers-kept-open", "created-career", "keepLocalOffersOpen")
    first_scope = value("created-career")["draftScope"]
    for n in range(1, 5):
        advice_id = "native-team-advice" if n == 1 else f"next-{n}-native-team-advice"
        report_id = "full-first-friendly-presentation" if n == 1 else f"next-{n}-full-friendly-presentation"
        weekly_id = "weekly-accounts-presentation" if n == 1 else f"next-{n}-weekly-accounts-presentation"
        ack_id = "weekly-ack-required-choices" if n == 1 else f"next-{n}-weekly-ack-required-choices"
        before_id = "opening-offers-kept-open" if n == 1 else f"next-{n}-ready-office"
        before, advice, played = value(before_id), value(advice_id), value(report_id)
        check(before["draftScope"] == first_scope, "main flow namespace changed")
        check(before["credits"]["balance"] == (500 if n == 1 else 499), "actual main-flow chronology differs")
        if n > 1:
            ready = value(f"next-{n}-ready-current-library")
            check(context(ready) == context(before) and ready["accountRevision"] == before["accountRevision"], "incoherent ready Library")
        check(context(advice) == context(before), "advice context mismatch")
        requests[advice_id] = {"action": "localTeamAdvice", "careerID": advice["careerID"], "expectedAccountRevision": advice["accountRevision"], "formation": advice["selection"]["formation"]}
        report = played["presentation"]["report"]
        check(report["fixture_index"] == n - 5 and report["competition_round"] == n and report["competition"] == "Pre-season friendly", "actual friendly correlation")
        check(played["weekly"] is None and played["continuation"] == "matchPresentation", "new match did not clear weekly")
        extra = {"selection": advice["selection"], "playbackMode": report["playback_mode"]}
        if n > 1:
            extra["fixtureIndex"] = n - 5
        command(report_id, before_id, "playLocalFirstFriendly" if n == 1 else "playLocalNextFriendly", **extra)
        command(weekly_id, report_id, "processLocalWeekly")
        command(ack_id, weekly_id, "acknowledgeLocalWeekly")
        previous_id = ack_id
        prefix = "generated-required-choice-" if n == 1 else f"next-{n}-required-choice-"
        for case in cases:
            if not case["id"].startswith(prefix):
                continue
            previous = value(previous_id)
            expired = sorted((p for p in previous["economy"]["squad_contracts"] if p["is_owned"] and p["age"] >= 18 and p["contract"]["games_remaining"] == 0), key=lambda p: p["selection_key"])
            trial = next((p for p in previous["living"]["youth"]["trialists"] if p["review_pending"] is True), None)
            if expired:
                action, extra = "releaseLocalExpiredPlayer", {"selectionKey": expired[0]["selection_key"]}
            elif trial:
                action = "retainLocalTrialist" if trial["trial_matches_remaining"] > 0 else "releaseLocalTrialist"
                extra = {"trialistKey": trial["trialist_key"]}
            else:
                check(previous["capabilities"]["keepOffersOpen"], "unobserved choice command")
                action, extra = "keepLocalOffersOpen", {}
            command(case["id"], previous_id, action, **extra)
            previous_id = case["id"]
        check(value(previous_id)["continuation"] == "office", "actual choices did not reach Office")
    command("all-four-current-save", previous_id, "saveLocalCareer")
    load = value("paid-load-origin-current-library")
    check(load["credits"]["balance"] == 500 and value("post-load-free-reconciliation")["credits"]["balance"] == 499, "one actual Load must follow round1")
    command("actual-uncertain-paid-load", "paid-load-origin-current-library", "loadLocalCareer", ownedCareerID=load["currentCareerID"])
    pending = value("pending-next-copy-ready-office")
    recovered = value("next-2-original-pending-recovered-full-report")
    check(pending["draftScope"] != first_scope and pending["credits"]["balance"] == recovered["credits"]["balance"] == 500, "separate pending-copy namespace/credits changed")
    command("next-2-actual-staged-outcome-unknown", "pending-next-copy-ready-office", "playLocalNextFriendly", fixtureIndex=-3, selection=recovered["selection"], playbackMode="full")
    command("next-2-original-pending-recovered-full-report", "next-2-restart-original-pending-library", "finishLocalPendingAction")
    groups = {}
    for case in cases:
        if "value" in case["reply"]:
            groups.setdefault(context(case["reply"]["value"]), []).append(case["id"])
    allowed_names = {f"local-controller012-public-{name}.json" for name in ["round1", "round2", "round3", "round4", "pending-next"]}
    check({part["label"] for part in parts} == allowed_names, "all five actual approved raw partitions required")
    index = {"schema_version": 1, "format": "native-r4-capture-index", "parts": [{"file": part["label"], "sha256": part["sha256"], "stage_ids": part["stage_ids"]} for part in parts], "semantic_requests": requests}
    payload = canonical(index) + b"\n"
    provenance = {"schema_version": 1, "fixture_sha256": sha(payload), "captures": parts, "source_revision": args.source_revision, "source_pins": producer["source_pins"], "envelope_canonical_sha256": hashes, "context_groups": list(groups.values()), "request_evidence": "Transparent requests from pinned --next-flow native call sites and actual public inputs; not JS create resolver/WK execution.", "chronology": "main round1 starts500; one actual Load after round1; main next2...4 are499; separate next-pending copy500", "adaptations": ["Small hash/stage/request index only. Native raw files, producers, envelopes, credits, IDs and contexts remain byte-identical."], "open": ["actual WK integration/screens/restart", "JS create resolver acceptance", "unobserved legacy save/create fault variants"]}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_bytes(payload)
    args.provenance.write_bytes(canonical(provenance) + b"\n")
    print("Exported", len(cases), "actual stages; SHA256", sha(payload))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--capture", type=Path, action="append", required=True)
    parser.add_argument("--capture-sha256", action="append", required=True)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--source-revision", required=True)
    parser.add_argument("--output", type=Path, default=Path(__file__).with_name("local-controller012-public.json"))
    parser.add_argument("--provenance", type=Path, default=Path(__file__).with_name("local-controller012-public.provenance.json"))
    try:
        extract(parser.parse_args())
    except (OSError, ValueError, KeyError, TypeError) as error:
        parser.exit(1, "Refused actual R4 fixture: " + str(error) + "\n")


if __name__ == "__main__":
    main()
