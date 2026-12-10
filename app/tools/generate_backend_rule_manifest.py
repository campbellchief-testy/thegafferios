#!/usr/bin/env python3
"""Build-only declared backend identity. No engine, account, network or runtime source scanning."""
import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import sys
import tempfile

INPUT = 'app/apple/LocalBackendBootstrap037/backend-source-inputs.json'
GENERATOR = 'app/tools/generate_backend_rule_manifest.py'
IDENTITY = 'app/apple/LocalBackendBootstrap037/LocalBackendBuildIdentity.swift'
MANIFEST = 'app/apple/LocalBackendBootstrap037/BackendRules-v1.json'
OUTPUTS = (IDENTITY, MANIFEST)
VERSIONS = {'rule_identity': 1, 'backend_authority': 1, 'backend_operation_codec': 1,
            'career_record_inner': 2, 'world_envelope': 1, 'sqlite_schema': 1, 'account_head_max': 3, 'account_claim_max': 2}
RESOURCES = {
    'world': ('app/apple/LocalGameEngine/Resources/next-world-v1.json',
              '81366671db5ccd260d14199fa7c6d43fb89684a9573900e505b35d3b7dc2297d', 1287434),
    'countries': ('app/apple/LocalGameEngine/Resources/countries-v1.json',
                  '4ef4425fdc1ffe09860135f4ffc0eb0a3cb9e51c684ae8a65be1d585cf644ad2', 13634),
}
MAX_MANIFEST = 128 * 1024
MAX_SOURCE = 16 * 1024 * 1024


def digest(data):
    return hashlib.sha256(data).hexdigest()


def canonical(value):
    return json.dumps(value, sort_keys=True, ensure_ascii=False,
                      separators=(',', ':'), allow_nan=False).encode('utf-8')


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError('Duplicate JSON key')
        result[key] = value
    return result


def path_for(root, relative):
    if not isinstance(relative, str) or not re.fullmatch(r'[A-Za-z0-9_./-]{1,256}', relative):
        raise ValueError('Invalid declared input path')
    parts = PurePosixPath(relative).parts
    if not parts or relative != '/'.join(parts) or any(p in ('.', '..') for p in parts) or relative.startswith('/'):
        raise ValueError('Nonrelative or unresolved input path')
    current = root
    for index, part in enumerate(parts):
        current = current / part
        info = current.lstat()
        if stat.S_ISLNK(info.st_mode):
            raise ValueError('Symlink input forbidden: ' + relative)
        if index != len(parts) - 1 and not stat.S_ISDIR(info.st_mode):
            raise ValueError('Non-directory input parent')
    if not stat.S_ISREG(info.st_mode) or current.resolve(strict=True) != current:
        raise ValueError('Nonregular or escaped input: ' + relative)
    return current


def read_input(root, relative):
    path = path_for(root, relative)
    before = path.stat()
    if before.st_size <= 0 or before.st_size > MAX_SOURCE:
        raise ValueError('Unsupported input size: ' + relative)
    data = path.read_bytes()
    after = path.lstat()
    if (before.st_dev, before.st_ino, before.st_size, before.st_mtime_ns) != (after.st_dev, after.st_ino, after.st_size, after.st_mtime_ns) or len(data) != before.st_size:
        raise ValueError('Input changed while read: ' + relative)
    return data


def build(root):
    description_bytes = read_input(root, INPUT)
    description = json.loads(description_bytes, object_pairs_hook=unique_object)
    if set(description) != {'schema_version', 'format', 'versions', 'sources', 'resources'} or type(description['schema_version']) is not int or description['schema_version'] != 1 or description['format'] != 'local-backend-source-inputs-v1':
        raise ValueError('Unsupported input description')
    versions = description['versions']
    if not isinstance(versions, dict) or set(versions) != set(VERSIONS) or any(type(versions[k]) is not int or versions[k] != v for k, v in VERSIONS.items()):
        raise ValueError('Unsupported declared backend formats')
    rows = description['sources']
    if not isinstance(rows, list) or not rows or len(rows) > 512 or any(not isinstance(p, str) for p in rows) or len(set(rows)) != len(rows):
        raise ValueError('Invalid or duplicate source list')
    if GENERATOR not in rows or INPUT not in rows or any(p in rows for p in OUTPUTS):
        raise ValueError('Incomplete provenance or identity hash cycle')
    snapshots = {INPUT: description_bytes}
    sources = {}
    for relative in sorted(rows):
        suffix = PurePosixPath(relative).suffix
        if relative not in (INPUT, GENERATOR) and (not relative.startswith('app/apple/') or suffix not in ('.swift', '.c', '.h')):
            raise ValueError('Unexpected source kind: ' + relative)
        if any(part.endswith('Tests') for part in PurePosixPath(relative).parts) or 'Test' in PurePosixPath(relative).name or relative.endswith('SQLiteProtectionProbe.swift'):
            raise ValueError('Development-only input forbidden')
        data = description_bytes if relative == INPUT else read_input(root, relative)
        snapshots[relative] = data
        sources[relative] = digest(data)
    if description['resources'] != {name: row[0] for name, row in RESOURCES.items()}:
        raise ValueError('Unexpected declared resources')
    resources = {}
    for name, (relative, expected, size) in RESOURCES.items():
        if relative in sources:
            raise ValueError('Resource duplicated as source')
        data = read_input(root, relative)
        if len(data) != size or digest(data) != expected:
            raise ValueError('Wrong pinned resource: ' + name)
        snapshots[relative] = data
        resources[name] = {'path': relative, 'sha256': expected, 'bytes': size}
    payload = {'format': 'local-backend-rules-v1', 'versions': VERSIONS,
               'sources': sources, 'resources': resources,
               'provenance': {'generator_path': GENERATOR, 'generator_sha256': sources[GENERATOR],
                              'input_description_path': INPUT, 'input_description_sha256': sources[INPUT]}}
    payload_hash = digest(canonical(payload))
    manifest = canonical({'schema_version': 1, 'payload': payload, 'sha256': payload_hash})
    if len(manifest) > MAX_MANIFEST:
        raise ValueError('Backend manifest exceeds its explicit limit')
    swift = ('// Generated from the explicit backend source payload. Do not edit.\n'
             '// Declared build identity, not runtime executable attestation.\n'
             'internal enum LocalBackendBuildIdentity {\n'
             f'    static let payloadSHA256 = "{payload_hash}"\n'
             f'    static let manifestSHA256 = "{digest(manifest)}"\n'
             f'    static let sourceCount = {len(sources)}\n'
             '}\n').encode('utf-8')
    # One checkout/snapshot: refuse a mixed or changing source graph before accepting outputs.
    for relative, data in snapshots.items():
        if read_input(root, relative) != data:
            raise ValueError('Declared input changed during generation: ' + relative)
    return {IDENTITY: swift, MANIFEST: manifest}, payload_hash


def output_path(root, relative):
    path = root / relative
    if path.parent.resolve(strict=True) != path.parent:
        raise ValueError('Nonphysical output directory')
    if path.exists() or path.is_symlink():
        if not stat.S_ISREG(path.lstat().st_mode):
            raise ValueError('Nonregular output')
    return path


def sync_directory(path):
    fd = os.open(path, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW)
    try:
        os.fsync(fd)
    finally:
        os.close(fd)


def write_outputs(root, values):
    staged = []
    try:
        for relative in OUTPUTS:
            path = output_path(root, relative)
            data = values[relative]
            if len(data) > MAX_MANIFEST:
                raise ValueError('Oversized generated output')
            fd, temporary = tempfile.mkstemp(prefix='.backend-rules-', dir=path.parent)
            staged.append((Path(temporary), path))
            os.fchmod(fd, 0o644)  # Public build metadata/resources, not account data.
            with os.fdopen(fd, 'wb') as stream:
                stream.write(data)
                stream.flush()
                os.fsync(stream.fileno())
        for temporary, path in staged:
            os.replace(temporary, path)
        sync_directory((root / MANIFEST).parent)
    finally:
        for temporary, _ in staged:
            temporary.unlink(missing_ok=True)


def invalidate_outputs(root):
    for relative in OUTPUTS:
        path = root / relative
        if path.parent.resolve(strict=True) != path.parent:
            raise ValueError('Cannot invalidate nonphysical output parent')
        path.unlink(missing_ok=True)
    sync_directory((root / MANIFEST).parent)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', help='Validate exact existing outputs without writing or invalidating')
    args = parser.parse_args()
    root = Path(__file__).resolve(strict=True).parents[2]
    try:
        if path_for(root, GENERATOR) != Path(__file__).absolute():
            raise ValueError('Generator must run from the same physical declared checkout')
        values, payload_hash = build(root)
        if args.check:
            for relative, expected in values.items():
                if read_input(root, relative) != expected:
                    raise ValueError('Stale generated backend output: ' + relative)
        else:
            write_outputs(root, values)
        print(('CHECKED' if args.check else 'GENERATED') + ' backend payload ' + payload_hash)
    except Exception as error:
        if not args.check:
            try:
                invalidate_outputs(root)
            except Exception:
                print('Backend output invalidation failed; generation is NOT accepted.', file=sys.stderr)
        print('Backend identity unavailable: ' + str(error), file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
