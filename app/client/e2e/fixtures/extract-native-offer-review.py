"""Extract the audited public combined offer-review/fourth cycle capture; never synthesize a game outcome.

Usage: python3 extract-native-offer-review.py <backend.json> <output-directory>
The input path is a local argument; committed provenance contains portable labels only.
"""
import argparse
import copy
import hashlib
import json
from pathlib import Path

CAPTURE_SHA256 = "7a0442a4e04753afb61a273bfc38c724ecdf9cea85ba319ccc7ff8a2b5451474"
SUMMARY_KEYS = ["fixture_index", "fixture_date", "competition", "competition_round", "home_club", "away_club", "home_goals", "away_goals", "penalties"]
SELECTION_KEYS = ["expected_version", "starting", "bench", "formation", "tactics", "playback_mode"]


def encoded(value):
    return json.dumps(value, ensure_ascii=False, separators=(",", ":")).encode()


def sha(value):
    return hashlib.sha256(encoded(value)).hexdigest()


def extract(capture):
    fourth = capture["offer_review"]
    # Select the genuine fourth command by its exact completed receipt operation identity.
    history = [h for h in fourth["history"] if h["receipt"]["effect"]["fixture_index"] == -1]
    assert len(history) == 1
    history = history[0]
    receipt, report, summary = (history[k] for k in ["receipt", "original_full_report", "summary"])
    originals = [r for r in fourth["recorded_originals"] if r["canonical"][4] == receipt["operation_id"]]
    assert len(originals) == 1
    canonical = originals[0]["canonical"]
    assert canonical[5:7] == [13, -1] and hashlib.sha256(b"career-match:v1\n" + encoded(canonical) + b"\n").hexdigest() == receipt["intent_sha256"]
    assert receipt["result_version"] == 14 and report["competition_round"] == 4
    assert report["fixture_index"] == -1 and [report["home_goals"], report["away_goals"]] == [3, 2]
    assert summary["effect"] == receipt["effect"]
    assert summary["timeline"] == [{k: a[k] for k in ["action_id", "minute", "commentary"]} for a in report["timeline"]]
    assert len(report["frames"]) == 479 and len(report["timeline"]) == 28
    models, stages = {}, {}
    for version in ["12", "13", "14", "15"]:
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
    assert weekly["expected_version"] == 14 and weekly["result_version"] == 15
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
    review_receipt = fourth["review_receipt"]
    review_canonical = fourth["review_canonical"]
    assert review_canonical[4] == review_receipt["operation_id"] and review_canonical[5] == 12
    assert hashlib.sha256(b"career-offer-review:v1\n" + encoded(review_canonical) + b"\n").hexdigest() == review_receipt["intent_sha256"]
    assert review_receipt["result_version"] == 13
    reviewed = fourth["public_stages"]["13"]["models"]["economy"]["incoming_offers"]
    assert [o["offer_key"] for o in reviewed] == review_receipt["effect"]["offer_keys"]
    assert all(o["status"] == "pending" and o["reviewed"] is True for o in reviewed)
    final_offers = fourth["public_stages"]["15"]["models"]["economy"]["incoming_offers"]
    assert [o["offer_key"] for o in final_offers if o.get("reviewed") is not True] == ["market-4-3"]
    fixture = {"accountID": receipt["account_id"], "careerID": receipt["career_id"], "models": models, "stages": stages, "selection": selection,
               "review": {"resultingVersion": 13, "review": review_receipt["effect"]}, "priorWeekly": {"resultingVersion": 12, "accounts": prior_weekly["effect"]},
               "match": {"presentation": "full", "resultingVersion": 14, "match": report},
               "compact": {"presentation": "compact", "resultingVersion": 14, "summary": compact},
               "weekly": {"resultingVersion": 15, "accounts": weekly["effect"]}}
    provenance = {"scope": "Actual combined review13/fourth14/weekly15 public HTTP data; browser native actions are mocked, not native/runtime UI acceptance.",
                  "capture_label": "offer-review023/http-run-003/backend.json", "capture_sha256": CAPTURE_SHA256,
                  "backend_source_commit": capture["source"]["revision"], "source_file_sha256": capture["source"]["sha256"],
                  "review_canonical": review_canonical, "review_intent_sha256": review_receipt["intent_sha256"], "original_review_receipt_sha256": sha(review_receipt), "original_canonical": canonical, "intent_sha256": receipt["intent_sha256"],
                  "report_identity_sha256": receipt["effect"]["report_identity_sha256"],
                  "original_receipt_sha256": sha(receipt), "original_report_sha256": sha(report), "original_summary_sha256": sha(summary),
                  "earlier_history": [{"receipt_sha256": sha(h["receipt"]), "report_sha256": sha(h["original_full_report"])} for h in [
                      {"receipt": capture["public_export"]["match_receipt"], "original_full_report": capture["public_export"]["original_report"]}, fourth["history"][0], fourth["history"][1]]],
                  "adaptations": ["Select original canonical by exact completed receipt operation_id; rejected fourth canonicals are not fixture authority.",
                                  "Keep saved.career public metadata only; raw saved.state is excluded.",
                                  "Deduplicate byte-identical seven public models by SHA256; clear unrelated economy.market arrays only.",
                                  "Preserve actual offers/contracts/queues/ledger/full479frames/28actions and original compact commentary. Opening12 has3unreviewed offers, review13 marks exactly those3pending offers reviewed, weekly15 adds real unreviewed market-4-3. No fabricated review16."],
                  "browser_variants": ["Unknown/lost/error/receipt/confirmation and deferred account/view replies are mocked native boundaries over actual data.", "Malformed inbox/oversizedbatch clones are negative eligibility variants only.", "Final-action cursor accelerates original playback presentation only, never authority."]}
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
    (args.output / "native-offer-review-public.json").write_bytes(data)
    (args.output / "native-offer-review-public.provenance.json").write_text(json.dumps(provenance, indent=2) + "\n")


if __name__ == "__main__":
    main()
