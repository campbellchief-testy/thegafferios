#!/usr/bin/env python3
"""Build-only complete selected-source identity. Never executed by the installed game."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile

WORLD = '81366671db5ccd260d14199fa7c6d43fb89684a9573900e505b35d3b7dc2297d'
COUNTRIES = '4ef4425fdc1ffe09860135f4ffc0eb0a3cb9e51c684ae8a65be1d585cf644ad2'
RESOURCES = {'world': ('app/apple/LocalGameEngine/Resources/next-world-v1.json', WORLD),
             'countries': ('app/apple/LocalGameEngine/Resources/countries-v1.json', COUNTRIES)}
COMPILED = {'.swift', '.c', '.m', '.mm'}

def digest(data):
    return hashlib.sha256(data).hexdigest()

def canonical(value):
    return json.dumps(value, sort_keys=True, ensure_ascii=False, separators=(',', ':')).encode('utf-8')

def listed_inputs(repo, filelist):
    rows = []
    for raw in filelist.read_text().splitlines():
        path = raw.strip()
        if not path or path.startswith('#'):
            continue
        path = path.replace('$(SRCROOT)/', 'app/apple/')
        if '$' in path or Path(path).is_absolute() or '..' in Path(path).parts or path in rows:
            raise ValueError('Invalid or duplicate explicit rule input')
        actual = repo / path
        if not actual.is_file() or actual.resolve() != actual.absolute():
            raise ValueError('Missing or noncanonical rule input: ' + path)
        rows.append(path)
    if not rows:
        raise ValueError('Empty rule input list')
    return rows

def selected_sources(repo, project):
    result = subprocess.run(['plutil', '-convert', 'json', '-o', '-', str(project)], check=True, capture_output=True)
    data = json.loads(result.stdout)
    objects = data['objects']
    root = objects[data['rootObject']]
    paths = {}
    def visit(key, parent):
        value = objects[key]
        tree = value.get('sourceTree', '<group>')
        base = project.parent.parent if tree == 'SOURCE_ROOT' else parent
        if tree not in ('<group>', 'SOURCE_ROOT'):
            return
        current = (base / value.get('path', '')).resolve()
        if value['isa'] == 'PBXGroup':
            for child in value.get('children', []):
                visit(child, current)
        elif value['isa'] == 'PBXFileReference':
            paths[key] = current
    visit(root['mainGroup'], project.parent.parent)
    targets = [objects[k] for k in root['targets'] if objects[k].get('name') == 'TheGaffer']
    if len(targets) != 1:
        raise ValueError('Expected one actual TheGaffer target')
    selected = set()
    for phase_id in targets[0]['buildPhases']:
        phase = objects[phase_id]
        if phase['isa'] != 'PBXSourcesBuildPhase':
            continue
        for build_id in phase.get('files', []):
            file_id = objects[build_id]['fileRef']
            path = paths.get(file_id)
            if path is None:
                raise ValueError('Unresolved selected source')
            selected.add(path.relative_to(repo).as_posix())
    if not selected:
        raise ValueError('No selected production sources')
    return selected

def generate(repo, filelist, project):
    rows = listed_inputs(repo, filelist)
    declared = {p for p in rows if Path(p).suffix in COMPILED}
    actual = selected_sources(repo, project)
    if declared != actual:
        raise ValueError('Compiled closure differs: missing=' + repr(sorted(actual-declared)) + '; unselected=' + repr(sorted(declared-actual)))
    sources = {}
    for path in rows:
        if Path(path).suffix in COMPILED | {'.h'}:
            sources[path] = digest((repo / path).read_bytes())
    resources = {}
    for name, (path, expected) in RESOURCES.items():
        if path not in rows or digest((repo / path).read_bytes()) != expected:
            raise ValueError('Wrong pinned resource: ' + name)
        resources[name] = expected
    if set(rows) != set(sources) | {p for p, _ in RESOURCES.values()}:
        raise ValueError('Unexpected unchecked input kind')
    payload = {'format': 'local-rules-v1', 'sources': sources, 'resources': resources}
    return canonical({'schema_version': 1, 'payload': payload, 'sha256': digest(canonical(payload))})

def write_atomic(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, temporary = tempfile.mkstemp(prefix='.local-rules-', dir=path.parent)
    try:
        with os.fdopen(fd, 'wb') as output:
            output.write(data)
            output.flush()
            os.fsync(output.fileno())
        os.replace(temporary, path)
        directory = os.open(path.parent, os.O_RDONLY)
        try:
            os.fsync(directory)
        finally:
            os.close(directory)
    finally:
        Path(temporary).unlink(missing_ok=True)

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--repo', required=True, type=Path)
    parser.add_argument('--inputs', required=True, type=Path)
    parser.add_argument('--project', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--bundle-output', type=Path)
    args = parser.parse_args()
    outputs = [args.output] + ([args.bundle_output] if args.bundle_output else [])
    # Invalidate both prior generated and prior packaged artifacts BEFORE any possible failure.
    for path in outputs:
        if path.name != 'LocalRules-v1.json':
            raise ValueError('Unexpected output artifact name')
        path.unlink(missing_ok=True)
    try:
        result = generate(args.repo.resolve(), args.inputs, args.project)
        for path in outputs:
            write_atomic(path, result)
    except BaseException:
        for path in outputs:
            path.unlink(missing_ok=True)
        raise

if __name__ == '__main__':
    main()
