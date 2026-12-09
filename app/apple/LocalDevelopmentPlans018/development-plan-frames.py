#!/usr/bin/env python3
"""Admit and extract the exact complete Development018 decoder frames."""
import argparse
import copy
import hashlib
import json
import re
import sys
from pathlib import Path

ARTIFACT_LIMIT = 100_000_000
FRAME_LIMIT = 16_777_216
PARTICIPANTS = {"false", "null", "missing", "true", "integer0"}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def metadata():
    executable = Path(sys.executable).resolve(strict=True)
    return {
        "helper_sha256": sha(Path(__file__).read_bytes()),
        "python_executable": str(executable),
        "python_sha256": sha(executable.read_bytes()),
        "python_version": sys.version,
    }


def encoded(value):
    return json.dumps(value, ensure_ascii=False, separators=(",", ":"),
                      allow_nan=False).encode("utf-8")


def patched(world, patches):
    require(isinstance(patches, list), "Declared patches must be a list")
    world = copy.deepcopy(world)
    for patch in patches:
        require(isinstance(patch, dict), "Invalid declared patch")
        path = patch.get("path")
        require(isinstance(path, list) and path, "Patch path must be nonempty")
        target = world
        for key in path[:-1]:
            require(isinstance(target, (dict, list)), "Invalid patch parent")
            if isinstance(target, list):
                require(type(key) is int and 0 <= key < len(target), "Invalid list index")
            else:
                require(isinstance(key, str) and key in target, "Missing object path")
            target = target[key]
        key = path[-1]
        if patch.get("remove", False):
            require(isinstance(target, dict) and isinstance(key, str),
                    "Only object-property removal is supported; no array-hole normalization")
            target.pop(key, None)
        else:
            require("value" in patch, "Patch value missing")
            if isinstance(target, list):
                require(type(key) is int and 0 <= key < len(target), "Invalid list replacement")
            else:
                require(isinstance(target, dict) and isinstance(key, str), "Invalid object replacement")
            target[key] = copy.deepcopy(patch["value"])
    return world


def frames(document):
    yield "contexts.json", None, document["contexts"]
    contexts = {row["id"]: row for row in document["contexts"]}
    for index, case in enumerate(document["cases"]):
        context = contexts[case["context_id"]]
        require("input_world" not in case and "input_result" not in case,
                "Case collides with reconstructed complete input fields")
        frame = dict(case)
        frame["input_world"] = patched(context["world"], case["declared_patches"])
        frame["input_result"] = context["result"]
        yield "case-%03d.json" % index, case["id"], frame


def admit(path, expected_sha):
    require(path.stat().st_size <= ARTIFACT_LIMIT, "Complete artifact exceeds 100MB")
    raw = path.read_bytes()
    require(len(raw) <= ARTIFACT_LIMIT, "Complete artifact exceeds 100MB")
    digest = sha(raw)
    if expected_sha is not None:
        require(digest == expected_sha, "Observed complete oracle SHA does not match")
    document = json.loads(raw)
    require(isinstance(document, dict) and type(document.get("schema_version")) is int
            and document["schema_version"] == 1, "Invalid oracle schema")
    oracle = document["oracle"]
    require(oracle["php_revision"] == "3bb0dc5576841afe3cd68cf4910514b552dc1c67",
            "Unexpected PHP oracle revision")
    require(oracle["accepted_013_input_sha256"] ==
            "1d0a88feec1e14347be4a76bce83f084ee43a3e81daad935e3462a0345a5e111",
            "Unexpected genuine Competitive013 input")
    actual_metadata = metadata()
    captured_metadata = oracle["frame_helper"]
    require(isinstance(captured_metadata, dict)
            and set(captured_metadata) == set(actual_metadata)
            and all(isinstance(value, str) and value for value in captured_metadata.values())
            and re.fullmatch(r"[0-9a-f]{64}", captured_metadata["python_sha256"]) is not None,
            "Incomplete captured frame helper/Python provenance")
    require(captured_metadata["helper_sha256"] == actual_metadata["helper_sha256"],
            "Actual frame helper algorithm differs")
    if expected_sha is None:
        require(captured_metadata == actual_metadata,
                "Prepublication Python metadata differs from actual capture")
    require(len(oracle["physical_packages"]) == 120, "Incomplete physical package provenance")
    require(set(oracle["participant_probes"]) == PARTICIPANTS, "Incomplete participant probes")
    contexts = document["contexts"]
    require(isinstance(contexts, list) and len(contexts) == 2, "Expected two complete contexts")
    require({row["id"] for row in contexts} == {"actual-home", "actual-away"},
            "Missing or duplicate genuine context")
    for row in contexts:
        require(isinstance(row["world"], dict) and isinstance(row["result"], dict),
                "Complete context world/private result missing")
    cases = document["cases"]
    require(isinstance(cases, list) and len(cases) == 18, "Expected 18 aggregate scenarios")
    ids = [row["id"] for row in cases]
    require(all(isinstance(name, str) and name for name in ids) and len(set(ids)) == 18,
            "Missing or duplicate scenario identity")
    for row in cases:
        require(row["context_id"] in {"actual-home", "actual-away"}
                and isinstance(row["steps"], list), "Invalid complete scenario")
    steps = sum(len(row["steps"]) for row in cases)
    require(steps == 29, "Expected 29 complete source step anchors")
    widths = []
    for name, identity, frame in frames(document):
        width = len(encoded(frame))
        require(width <= FRAME_LIMIT,
                "%s complete consumed frame exceeds 16MiB; no clipping or cap rise" % name)
        widths.append({"file": name, "id": identity, "bytes": width})
    return document, {
        "fixture_sha256": digest,
        "bytes": len(raw),
        "cases": len(cases),
        "steps": steps,
        "contexts_bytes": widths[0]["bytes"],
        "max_case_bytes": max(row["bytes"] for row in widths[1:]),
        "case_frames": widths[1:],
        "frame_helper": actual_metadata,
        "captured_frame_helper": captured_metadata,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--metadata", action="store_true")
    mode.add_argument("--validate", type=Path, metavar="STAGED_ORACLE")
    mode.add_argument("--extract", type=Path, metavar="ORACLE")
    parser.add_argument("output_dir", nargs="?", type=Path)
    parser.add_argument("--expected-sha256")
    args = parser.parse_args()
    if args.metadata:
        require(args.output_dir is None and args.expected_sha256 is None, "Metadata accepts no file arguments")
        print(json.dumps(metadata(), sort_keys=True))
        return
    if args.validate:
        require(args.output_dir is None and args.expected_sha256 is None, "Validation is read-only")
    else:
        require(args.output_dir is not None and args.expected_sha256 is not None
                and re.fullmatch(r"[0-9a-f]{64}", args.expected_sha256) is not None,
                "Extraction requires output directory and measured oracle SHA")
    document, report = admit(args.validate or args.extract, args.expected_sha256)
    if args.extract:
        output = args.output_dir
        require(output.is_dir() and not any(output.iterdir()), "Extraction needs an existing empty output directory")
        # All complete frames have passed admission before the first output file is written.
        for name, _, frame in frames(document):
            with (output / name).open("xb") as stream:
                stream.write(encoded(frame))
    print(json.dumps(report, sort_keys=True))


if __name__ == "__main__":
    try:
        main()
    except (ValueError, TypeError, KeyError, IndexError, OSError) as error:
        print("Development018 frame admission failed: %s" % error, file=sys.stderr)
        sys.exit(1)
