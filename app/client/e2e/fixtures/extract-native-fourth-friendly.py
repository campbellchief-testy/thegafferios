"""Extract the audited public fourth-cycle capture; never synthesize a game outcome.

Usage: python3 extract-native-fourth-friendly.py <backend.json> <output-directory>
The input path is a local argument; committed provenance contains portable labels only.
"""
import argparse
import copy
import hashlib
import json
from pathlib import Path

CAPTURE_SHA256 = "f091fc916a92d49eaba630a614c7eb310d7d308593d3c41744494d51432eb5a6"
SUMMARY_KEYS = ["fixture_index", "fixture_date", "competition", "competition_round", "home_club", "away_club", "home_goals", "away_goals", "penalties"]
SELECTION_KEYS = ["expected_version", "starting", "bench", "formation", "tactics", "playback_mode"]


def encoded(value):
    return json.dumps(value, ensure_ascii=False, separators=(",", ":")).encode()


def sha(value):
    return hashlib.sha256(encoded(value)).hexdigest()


def extract(capture):
    fourth = capture["fourth_friendly"]
    # Select the genuine fourth command by its exact completed receipt operation identity.
    history = [h for h in fourth["history"] if h["receipt"]["effect"]["fixture_index"] == -1]
    assert len(history) == 1
    history = history[0]
    receipt, report, summary = (history[k] for k in ["receipt", "original_full_report", "summary"])
    originals = [r for r in fourth["recorded_originals"] if r["canonical"][4] == receipt["operation_id"]]
    assert len(originals) == 1
    canonical = originals[0]["canonical"]
    assert canonical[5:7] == [12, -1] and hashlib.sha256(b"career-match:v1\n" + encoded(canonical) + b"\n").hexdigest() == receipt["intent_sha256"]
    assert receipt["result_version"] == 13 and report["competition_round"] == 4
    assert report["fixture_index"] == -1 and [report["home_goals"], report["away_goals"]] == [3, 2]
    assert summary["effect"] == receipt["effect"]
    assert summary["timeline"] == [{k: a[k] for k in ["action_id", "minute", "commentary"]} for a in report["timeline"]]
    assert len(report["frames"]) == 479 and len(report["timeline"]) == 28
    models, stages = {}, {}
    for version in ["12", "13", "14"]:
        source = fourth["public_stages"][version]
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
    assert weekly["expected_version"] == 13 and weekly["result_version"] == 14
    assert weekly["effect"]["source_match_operation_id"] == receipt["operation_id"]
    compact = {k: summary["effect"][k] for k in SUMMARY_KEYS}
    compact["timeline"] = summary["timeline"]
    command = history["original_command"]
    selection = {k: command[k] for k in SELECTION_KEYS}
    for k in ["individual_tactics", "mentality", "planned_substitutions"]:
        if k in command:
            selection[k] = command[k]
    selection.setdefault("individual_tactics", {})
    prior_weekly = fourth["history"][1]["weekly"]
    assert prior_weekly["result_version"] == 12
    opening_offers = fourth["public_stages"]["12"]["models"]["economy"]["incoming_offers"]
    assert len(opening_offers) == 3 and all(o["status"] == "pending" and "reviewed" not in o for o in opening_offers)
    fixture = {"accountID": receipt["account_id"], "careerID": receipt["career_id"], "models": models, "stages": stages, "selection": selection,
               "priorWeekly": {"resultingVersion": 12, "accounts": prior_weekly["effect"]},
               "match": {"presentation": "full", "resultingVersion": 13, "match": report},
               "compact": {"presentation": "compact", "resultingVersion": 13, "summary": compact},
               "weekly": {"resultingVersion": 14, "accounts": weekly["effect"]}}
    provenance = {"scope": "Actual standalone fourth-cycle public HTTP data; no combined review-to-fourth UI proof. Browser native actions are mocked.",
                  "capture_label": "fourth-friendly022/http-run-002/backend.json", "capture_sha256": CAPTURE_SHA256,
                  "backend_source_commit": capture["source"]["revision"], "source_file_sha256": capture["source"]["sha256"],
                  "original_canonical": canonical, "intent_sha256": receipt["intent_sha256"],
                  "report_identity_sha256": receipt["effect"]["report_identity_sha256"],
                  "original_receipt_sha256": sha(receipt), "original_report_sha256": sha(report), "original_summary_sha256": sha(summary),
                  "earlier_history": [{"receipt_sha256": sha(h["receipt"]), "report_sha256": sha(h["original_full_report"])} for h in [
                      {"receipt": capture["public_export"]["match_receipt"], "original_full_report": capture["public_export"]["original_report"]}, fourth["history"][0], fourth["history"][1]]],
                  "adaptations": ["Select original canonical by exact completed receipt operation_id; rejected fourth canonicals are not fixture authority.",
                                  "Keep saved.career public metadata only; raw saved.state is excluded.",
                                  "Deduplicate byte-identical seven public models by SHA256; clear unrelated economy.market arrays only.",
                                  "Preserve actual offers/contracts/queues/ledger/full479frames/28actions and original compact commentary. Opening12 offers remain exactly pending and unreviewed; no combined review-to-fourth UI path is claimed."],
                  "browser_variants": ["Opening12 absent reviewed flags are genuine; explicitfalse and corruptstringtrue clones are negative admission tests only.", "Restored compact/check/freeResume actions are mocked native boundaries over actual standalone13 data, not evidence of a supported review-to-fourth path."]}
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
    (args.output / "native-fourth-friendly-public.json").write_bytes(data)
    (args.output / "native-fourth-friendly-public.provenance.json").write_text(json.dumps(provenance, indent=2) + "\n")


if __name__ == "__main__":
    main()
