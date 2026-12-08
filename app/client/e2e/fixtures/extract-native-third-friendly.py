"""Extract the audited public third-cycle capture; never synthesize a game outcome.

Usage: python3 extract-native-third-friendly.py <backend.json> <output-directory>
The input path is a local argument; committed provenance contains portable labels only.
"""
import argparse
import copy
import hashlib
import json
from pathlib import Path

CAPTURE_SHA256 = "333d78e2466915e6192e8ccc9c67cd878134e2e708e904396a99459351971917"
SUMMARY_KEYS = ["fixture_index", "fixture_date", "competition", "competition_round", "home_club", "away_club", "home_goals", "away_goals", "penalties"]
SELECTION_KEYS = ["expected_version", "starting", "bench", "formation", "tactics", "playback_mode"]


def encoded(value):
    return json.dumps(value, ensure_ascii=False, separators=(",", ":")).encode()


def sha(value):
    return hashlib.sha256(encoded(value)).hexdigest()


def extract(capture):
    third = capture["third_friendly"]
    # There are also deliberately rejected third canonicals at versions7/8/9.
    history = [h for h in third["history"] if h["receipt"]["effect"]["fixture_index"] == -2]
    assert len(history) == 1
    history = history[0]
    receipt, report, summary = (history[k] for k in ["receipt", "original_full_report", "summary"])
    originals = [r for r in third["recorded_originals"] if r["canonical"][4] == receipt["operation_id"]]
    assert len(originals) == 1
    canonical = originals[0]["canonical"]
    assert canonical[5:7] == [10, -2] and hashlib.sha256(b"career-match:v1\n" + encoded(canonical) + b"\n").hexdigest() == receipt["intent_sha256"]
    assert receipt["result_version"] == 11 and report["competition_round"] == 3
    assert report["fixture_index"] == -2 and [report["home_goals"], report["away_goals"]] == [2, 1]
    assert summary["effect"] == receipt["effect"]
    assert summary["timeline"] == [{k: a[k] for k in ["action_id", "minute", "commentary"]} for a in report["timeline"]]
    assert len(report["frames"]) == 495 and len(report["timeline"]) == 30
    models, stages = {}, {}
    for version in ["10", "11", "12"]:
        source = third["public_stages"][version]
        assert source["saved"]["career"]["version"] == int(version)
        assert source["credits"]["balance"] == 499
        projections = {}
        for name, original in source["models"].items():
            model = copy.deepcopy(original)
            if name == "economy":
                model["market"] = []  # Unrelated catalogue only; offers/contracts/queues retained.
            key = sha(model)
            models[key] = model
            projections[name] = key
        assert len(projections) == 7
        stages[version] = {"career": source["saved"]["career"], "credits": source["credits"], "projections": projections}
    weekly = history["weekly"]
    assert weekly["expected_version"] == 11 and weekly["result_version"] == 12
    assert weekly["effect"]["source_match_operation_id"] == receipt["operation_id"]
    final = third["public_stages"]["12"]["models"]
    assert not any(p["review_pending"] for p in final["living"]["youth"]["trialists"])
    assert not any(p["is_owned"] and p["age"] >= 18 and p["renewal"]["expired"] for p in final["economy"]["squad_contracts"])
    compact = {k: summary["effect"][k] for k in SUMMARY_KEYS}
    compact["timeline"] = summary["timeline"]
    command = history["original_command"]
    selection = {k: command[k] for k in SELECTION_KEYS}
    for k in ["individual_tactics", "mentality", "planned_substitutions"]:
        if k in command:
            selection[k] = command[k]
    selection.setdefault("individual_tactics", {})
    release = third["release_receipt"]
    assert release["result_version"] == 10 and release["effect"]["action"] == "release-trialist"
    fixture = {"accountID": receipt["account_id"], "careerID": receipt["career_id"], "models": models, "stages": stages, "selection": selection,
               "priorDecision": {"resultingVersion": 10, "decision": release["effect"]},
               "match": {"presentation": "full", "resultingVersion": 11, "match": report},
               "compact": {"presentation": "compact", "resultingVersion": 11, "summary": compact},
               "weekly": {"resultingVersion": 12, "accounts": weekly["effect"]}}
    provenance = {"scope": "Actual audited third-cycle public HTTP data; browser native bridge/actions remain mocked.",
                  "capture_label": "third-friendly020/http-run-003/backend.json", "capture_sha256": CAPTURE_SHA256,
                  "backend_source_commit": capture["source"]["revision"], "source_file_sha256": capture["source"]["sha256"],
                  "original_canonical": canonical, "intent_sha256": receipt["intent_sha256"],
                  "report_identity_sha256": receipt["effect"]["report_identity_sha256"],
                  "original_receipt_sha256": sha(receipt), "original_report_sha256": sha(report), "original_summary_sha256": sha(summary),
                  "earlier_history": [{"receipt_sha256": sha(h["receipt"]), "report_sha256": sha(h["original_full_report"])} for h in [
                      {"receipt": capture["public_export"]["match_receipt"], "original_full_report": capture["public_export"]["original_report"]}, third["history"][0]]],
                  "adaptations": ["Select original canonical by exact completed receipt operation_id; rejected third canonicals are not fixture authority.",
                                  "Keep saved.career public metadata only; raw saved.state is excluded.",
                                  "Deduplicate byte-identical seven public models by SHA256; clear unrelated economy.market arrays only.",
                                  "Preserve actual offers/contracts/queues/ledger/full495frames/30actions and original compact commentary. No extra decision at weekly12; actual queues empty."],
                  "browser_variants": ["Unknown/receipt failure, compact restart and shared admission are mocked native-boundary outcomes.", "Read/version failures and changed epoch are test-only boundary faults.",
                                        "pending-third deliberately exposes older completed Decision/weekly statuses alongside pending match to stress client precedence; native normal pending policy hides them.", "Mixed fixture pair is a negative display clone only.", "Last-action playback cursor accelerates presentation only, never native authority."]}
    return fixture, provenance


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("capture", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    raw = args.capture.read_bytes()
    assert hashlib.sha256(raw).hexdigest() == CAPTURE_SHA256, "Unreviewed capture"
    fixture, provenance = extract(json.loads(raw))
    data = encoded(fixture) + b"\n"
    provenance["fixture_sha256"] = hashlib.sha256(data).hexdigest()
    args.output.mkdir(parents=True, exist_ok=True)
    (args.output / "native-third-friendly-public.json").write_bytes(data)
    (args.output / "native-third-friendly-public.provenance.json").write_text(json.dumps(provenance, indent=2) + "\n")


if __name__ == "__main__":
    main()
