#!/usr/bin/env python3
"""Target-only offline build preparation. Never opens game state or regenerates rule identity."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

MANIFEST = 'app/apple/LocalBackendDevelopmentHost065/host-inputs.json'
PROJECT = 'app/apple/TheGaffer.xcodeproj/project.pbxproj'
TARGET = 'TheGafferBackendDevelopment'
BUNDLE = 'uk.co.thegafferfootballgame.backend-development'

def canonical(value):
    return json.dumps(value, sort_keys=True, ensure_ascii=False, separators=(',', ':')).encode()

def sha(data):
    return hashlib.sha256(data).hexdigest()

def require(condition, message):
    if not condition:
        raise RuntimeError(message)

def file(root, relative):
    p = root / relative
    require(not p.is_symlink() and p.is_file() and p.resolve().is_relative_to(root), 'unsafe input: '+relative)
    return p

def hashes(root, mapping):
    for p, expected in mapping.items():
        require(sha(file(root, p).read_bytes()) == expected, 'changed input: '+p)

def tree(root):
    result = {}
    for p in sorted(root.rglob('*')):
        name = p.relative_to(root).as_posix()
        if p.is_symlink():
            require(p.resolve().is_relative_to(root.resolve()), 'external dependency symlink: '+name)
            result[name] = {'symlink': os.readlink(p)}
        elif p.is_file():
            result[name] = {'sha256': sha(p.read_bytes())}
    return {'sha256': sha(canonical(result)), 'entries': len(result)}

def verify_project(root, inputs):
    project = json.loads(subprocess.check_output(['/usr/bin/plutil', '-convert', 'json', '-o', '-', str(root / PROJECT)]))
    objects = project['objects']; spec = inputs['project']
    for key, expected in spec['original_containers'].items():
        value = dict(objects[key])
        field, addition = spec['container_additions'][key]
        require(value[field].count(addition) == 1, 'missing/duplicate development container member')
        value[field] = [x for x in value[field] if x != addition]
        require(value == expected, 'original project container changed')
    target = objects[spec['target_id']]
    require(target['name'] == TARGET and target['productType'] == 'com.apple.product-type.application', 'wrong development target')
    sources = objects[spec['sources_id']]['files']
    actual = [objects[objects[x]['fileRef']]['path'] for x in sources]
    require(actual == [p.removeprefix('app/apple/') for p in inputs['compile_sources']], 'development source membership mismatch')
    resources = objects[spec['resources_id']]['files']
    require([objects[objects[x]['fileRef']]['path'] for x in resources] == spec['resource_paths'], 'development resource membership mismatch')
    require(target['buildPhases'] == spec['phase_ids'] and target['dependencies'] == [], 'unexpected development phases/dependencies')
    for config in objects[target['buildConfigurationList']]['buildConfigurations']:
        settings = objects[config]['buildSettings']
        require(settings['PRODUCT_BUNDLE_IDENTIFIER'] == BUNDLE and settings['SUPPORTED_PLATFORMS'] == 'iphonesimulator' and settings['SDKROOT'] == 'iphonesimulator', 'unsupported target platform')
        require('CODE_SIGN_ENTITLEMENTS' not in settings and not settings.get('DEVELOPMENT_TEAM'), 'unexpected development signing capability')
    production = spec['accepted_production_target']; normal = objects[production['target_id']]
    require(normal == production['target'], 'production target semantics changed')
    source_phase = objects[production['sources_id']]
    require({key: value for key, value in source_phase.items() if key != 'files'} == production['sources_phase'], 'production source phase changed')
    production_sources = [objects[objects[item]['fileRef']]['path'] for item in source_phase['files']]
    excluded = set(production['source_exclusions'])
    expected_sources = [path.removeprefix('app/apple/') for path in inputs['compile_sources'] if path not in excluded] + production['source_additions']
    require(len(production_sources) == production['source_count'] and len(production_sources) == len(set(production_sources)) and set(production_sources) == set(expected_sources), 'production source membership mismatch')
    resource_phase = objects[production['resources_id']]
    require({key: value for key, value in resource_phase.items() if key != 'files'} == production['resources_phase'], 'production resource phase changed')
    production_resources = [objects[objects[item]['fileRef']]['path'] for item in resource_phase['files']]
    require(production_resources == production['resource_paths'], 'production resource membership mismatch')
    require(objects[production['prepare_phase_id']] == production['prepare_phase'] and objects[production['frameworks_phase_id']] == production['frameworks_phase'], 'production build phase changed')
    for config in objects[normal['buildConfigurationList']]['buildConfigurations']:
        settings = objects[config]['buildSettings']
        require(settings['PRODUCT_BUNDLE_IDENTIFIER'] == production['bundle_id'] and settings['CODE_SIGN_ENTITLEMENTS'] == 'TheGaffer/TheGaffer.entitlements', 'production signing or bundle changed')
    return sha(file(root, PROJECT).read_bytes())

def verify(root, inputs):
    require(inputs['schema_version'] == 1 and inputs['bundle_id'] == BUNDLE, 'unsupported build description')
    hashes(root, inputs['accepted_source_hashes'])
    hashes(root, inputs['client_hashes'])
    hashes(root, inputs['reference_hashes'])
    hashes(root, {p: v['sha256'] for p, v in inputs['resources'].items()})
    for p in inputs['host_sources']:
        file(root, p)
    backend = json.loads(file(root, inputs['backend_manifest']).read_bytes())
    require(backend['sha256'] == inputs['backend_payload_sha256'] == sha(canonical(backend['payload'])), 'backend payload mismatch')
    require(len(backend['payload']['sources']) == 127, 'backend source closure mismatch')
    hashes(root, backend['payload']['sources'])
    for v in backend['payload']['resources'].values():
        data = file(root, v['path']).read_bytes()
        require(len(data) == v['bytes'] and sha(data) == v['sha256'], 'backend resource mismatch')
    literal = file(root, inputs['backend_identity']).read_text()
    require('static let payloadSHA256 = "'+backend['sha256']+'"' in literal and 'static let manifestSHA256 = "'+sha(file(root, inputs['backend_manifest']).read_bytes())+'"' in literal and 'static let sourceCount = 127' in literal, 'compiled backend identity mismatch')
    return verify_project(root, inputs)

def main():
    root = Path(__file__).resolve().parents[2]
    inputs = json.loads(file(root, MANIFEST).read_bytes())
    # An explicit verification mode reads source metadata only; it never builds or touches account state.
    if sys.argv[1:] == ['--verify-inputs']:
        project_hash = verify(root, inputs)
        print(json.dumps({'verified': True, 'compiled_sources': len(inputs['compile_sources']), 'project_sha256': project_hash, 'backend_payload_sha256': inputs['backend_payload_sha256']}))
        return
    require(not sys.argv[1:], 'unsupported arguments')
    require(os.environ.get('TARGET_NAME') == TARGET and os.environ.get('CONFIGURATION') == 'Debug' and os.environ.get('PLATFORM_NAME') == 'iphonesimulator', 'DEBUG Simulator target only')
    derived = Path(os.environ['DERIVED_FILE_DIR']).resolve()
    require(derived.is_dir() and derived != root and not root.is_relative_to(derived) and not derived.is_relative_to(root), 'private derived directory required')
    stage = derived / 'BackendDevelopment'
    # Invalidate target-only prior resources BEFORE any validation/build failure can leave stale output.
    if stage.exists():
        require(not stage.is_symlink() and stage.is_dir(), 'unsafe prior target resources')
        shutil.rmtree(stage)
    private = derived / 'BackendDevelopmentWork'
    if private.exists():
        require(not private.is_symlink() and private.is_dir(), 'unsafe prior private build')
        shutil.rmtree(private)
    try:
        project_hash = verify(root, inputs)
        dep = Path(os.environ['GAFFER_BACKEND_DEPENDENCIES']).resolve()
        require(dep.name == 'node_modules' and dep.is_dir(), 'explicit accepted dependency directory required')
        require(sha((dep / '.package-lock.json').read_bytes()) == inputs['dependencies']['installed_lock_sha256'], 'unaccepted installed lock')
        require(len(json.loads((dep / '.package-lock.json').read_bytes())['packages']) == 52, 'unaccepted dependency package count')
        require(tree(dep) == inputs['dependencies']['tree'], 'unaccepted dependency bytes')
        private.mkdir(mode=0o700)
        copy_root = private / 'repository'; client = copy_root / 'app/client'
        for p in list(inputs['client_hashes']) + list(inputs['reference_hashes']):
            destination = copy_root / p; destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(file(root, p), destination)
        shutil.copytree(dep, client / 'node_modules', symlinks=True)
        require(tree(client / 'node_modules') == inputs['dependencies']['tree'], 'dependency copy mismatch')
        env = dict(os.environ, CI='1', npm_config_offline='true', npm_config_audit='false', npm_config_fund='false')
        node = shutil.which('node'); require(node is not None, 'node unavailable')
        subprocess.run([node, str(client / 'node_modules/typescript/bin/tsc'), '-b'], cwd=client, env=env, check=True)
        subprocess.run([node, str(client / 'node_modules/vite/bin/vite.js'), 'build'], cwd=client, env=env, check=True)
        require(tree(dep) == inputs['dependencies']['tree'], 'shared dependency bytes changed')
        require(verify(root, inputs) == project_hash, 'source changed while preparing development resources')
        ready = private / 'resources'; ready.mkdir()
        shutil.copytree(client / 'dist', ready / 'Web', symlinks=False)
        require((ready / 'Web/index.html').is_file(), 'missing built document')
        for p, resource in inputs['resources'].items():
            shutil.copyfile(file(root, p), ready / resource['bundle_name'])
        web = {p.relative_to(ready / 'Web').as_posix(): sha(p.read_bytes()) for p in sorted((ready / 'Web').rglob('*')) if p.is_file()}
        source_hashes = dict(inputs['accepted_source_hashes'])
        for p in inputs['host_sources'] + inputs['build_source_paths']:
            source_hashes[p] = sha(file(root, p).read_bytes())
        source_hashes[PROJECT] = project_hash
        receipt = {'schema_version': 1, 'bundle_id': BUNDLE, 'backend_payload_sha256': inputs['backend_payload_sha256'], 'sources': source_hashes, 'client': inputs['client_hashes'], 'reference_assets': inputs['reference_hashes'], 'dependencies': inputs['dependencies'], 'resources': inputs['resources'], 'web': web, 'compiled_sources': inputs['compile_sources'], 'limitation': 'Declared build inputs; not executable attestation or production profile authority.'}
        (ready / 'BackendDevelopmentBuildReceipt.json').write_bytes(canonical(receipt))
        os.rename(ready, stage)
        print(json.dumps({'prepared': str(stage), 'compiled_sources': len(inputs['compile_sources']), 'web_files': len(web), 'backend_payload_sha256': inputs['backend_payload_sha256']}))
    except BaseException:
        if stage.exists() and not stage.is_symlink():
            shutil.rmtree(stage)
        raise

if __name__ == '__main__':
    main()
