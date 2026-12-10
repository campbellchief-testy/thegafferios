#!/usr/bin/env python3
"""Prepare verified real-target resources without touching source Web or any profile."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

import prepare_backend_development_host as common

MANIFEST = 'app/apple/LocalBackendProductionHost078/host-inputs.json'
PROJECT = 'app/apple/TheGaffer.xcodeproj/project.pbxproj'
STAGE = 'BackendProduction'
RECEIPT = 'BackendProductionBuildReceipt.json'

def require(condition, message):
    if not condition:
        raise RuntimeError(message)

def target(root, project, name):
    objects = project['objects']
    matches = [(key, value) for key, value in objects.items() if value.get('isa') == 'PBXNativeTarget' and value.get('name') == name]
    require(len(matches) == 1, 'missing/duplicate target: '+name)
    return matches[0]

def phase_paths(objects, phase_id):
    return [objects[objects[item]['fileRef']]['path'] for item in objects[phase_id]['files']]

def verify_project(root, spec, shared):
    project = json.loads(subprocess.check_output(['/usr/bin/plutil', '-convert', 'json', '-o', '-', str(root / PROJECT)]))
    objects = project['objects']; target_id, selected = target(root, project, spec['target']['name'])
    require(target_id == spec['target']['id'] and selected['buildPhases'] == spec['target']['phase_ids'], 'production target phases changed')
    excluded = set(spec['target']['source_exclusions'])
    expected = [path.removeprefix('app/apple/') for path in shared['compile_sources'] if path not in excluded] + spec['target']['source_additions']
    actual = phase_paths(objects, spec['target']['source_phase_id'])
    require(len(actual) == spec['target']['source_count'] and len(actual) == len(set(actual)) and set(actual) == set(expected), 'production source membership changed')
    require(phase_paths(objects, spec['target']['resource_phase_id']) == spec['target']['resource_paths'], 'production resources changed')
    for configuration_id in objects[selected['buildConfigurationList']]['buildConfigurations']:
        settings = objects[configuration_id]['buildSettings']
        require(settings['PRODUCT_BUNDLE_IDENTIFIER'] == spec['bundle_id'] and settings['CODE_SIGN_ENTITLEMENTS'] == 'TheGaffer/TheGaffer.entitlements', 'production signing or bundle changed')
    _, development = target(root, project, 'TheGafferBackendDevelopment')
    development_sources = phase_paths(objects, shared['project']['sources_id'])
    require(development['buildPhases'] == shared['project']['phase_ids'] and development_sources == [path.removeprefix('app/apple/') for path in shared['compile_sources']], 'development target changed')
    resources = phase_paths(objects, shared['project']['resources_id'])
    require(resources == shared['project']['resource_paths'], 'development resources changed')
    return common.sha(common.file(root, PROJECT).read_bytes()), actual

def verify(root, spec):
    require(spec['schema_version'] == 1 and spec['format'] == 'backend-production-host-inputs-v1', 'unsupported production description')
    shared_path = common.file(root, spec['shared_inputs'])
    require(common.sha(shared_path.read_bytes()) == spec['shared_inputs_sha256'], 'shared input description changed')
    shared = json.loads(shared_path.read_bytes())
    accepted={path:value for path,value in shared['accepted_source_hashes'].items() if path not in spec['source_overrides']}
    common.hashes(root, accepted);common.hashes(root, spec['source_overrides']);common.hashes(root, shared['client_hashes']);common.hashes(root, shared['reference_hashes'])
    common.hashes(root, {path:value['sha256'] for path, value in shared['resources'].items()})
    backend = json.loads(common.file(root, shared['backend_manifest']).read_bytes())
    require(backend['sha256'] == shared['backend_payload_sha256'] == common.sha(common.canonical(backend['payload'])), 'backend payload changed')
    require(len(backend['payload']['sources']) == 127, 'backend closure changed');common.hashes(root, backend['payload']['sources'])
    literal = common.file(root, shared['backend_identity']).read_text()
    require('static let payloadSHA256 = "'+backend['sha256']+'"' in literal and 'static let manifestSHA256 = "'+common.sha(common.file(root, shared['backend_manifest']).read_bytes())+'"' in literal, 'compiled backend identity changed')
    project_hash, sources = verify_project(root, spec, shared)
    return shared, project_hash, sources

def main():
    root = Path(__file__).resolve().parents[2]
    spec = json.loads(common.file(root, MANIFEST).read_bytes())
    shared, project_hash, sources = verify(root, spec)
    if sys.argv[1:] == ['--verify-inputs']:
        print(json.dumps({'verified':True,'compiled_sources':len(sources),'project_sha256':project_hash,'backend_payload_sha256':shared['backend_payload_sha256']}));return
    require(not sys.argv[1:], 'unsupported arguments')
    require(os.environ.get('TARGET_NAME') == spec['target']['name'] and os.environ.get('PLATFORM_NAME') in ('iphonesimulator','iphoneos'), 'real iOS target only')
    derived = Path(os.environ['DERIVED_FILE_DIR']).resolve();require(derived.is_dir() and not root.is_relative_to(derived) and not derived.is_relative_to(root), 'private derived directory required')
    stage = derived / STAGE
    if stage.exists():require(stage.is_dir() and not stage.is_symlink(), 'unsafe prior resources');shutil.rmtree(stage)
    private = derived / (STAGE+'Work')
    if private.exists():require(private.is_dir() and not private.is_symlink(), 'unsafe prior work');shutil.rmtree(private)
    try:
        dependency = Path(os.environ['GAFFER_BACKEND_DEPENDENCIES']).resolve()
        require(dependency.name == 'node_modules' and dependency.is_dir(), 'explicit accepted dependencies required')
        require(common.sha((dependency/'.package-lock.json').read_bytes()) == shared['dependencies']['installed_lock_sha256'] and common.tree(dependency) == shared['dependencies']['tree'], 'dependency bytes changed')
        private.mkdir(mode=0o700);copy_root=private/'repository';client=copy_root/'app/client'
        for path in list(shared['client_hashes'])+list(shared['reference_hashes']):
            destination=copy_root/path;destination.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(common.file(root,path),destination)
        shutil.copytree(dependency,client/'node_modules',symlinks=True)
        environment=dict(os.environ,CI='1',npm_config_offline='true',npm_config_audit='false',npm_config_fund='false')
        node=shutil.which('node');require(node is not None,'node unavailable')
        subprocess.run([node,str(client/'node_modules/typescript/bin/tsc'),'-b'],cwd=client,env=environment,check=True)
        subprocess.run([node,str(client/'node_modules/vite/bin/vite.js'),'build'],cwd=client,env=environment,check=True)
        require(common.tree(dependency) == shared['dependencies']['tree'],'shared dependencies changed')
        current, current_project, current_sources = verify(root,spec);require(current_project == project_hash and current_sources == sources,'inputs changed during preparation')
        ready=private/'resources';ready.mkdir();shutil.copytree(client/'dist',ready/'Web')
        for path, resource in shared['resources'].items():shutil.copyfile(common.file(root,path),ready/resource['bundle_name'])
        web={path.relative_to(ready/'Web').as_posix():common.sha(path.read_bytes()) for path in sorted((ready/'Web').rglob('*')) if path.is_file()}
        receipt={'schema_version':1,'bundle_id':spec['bundle_id'],'backend_payload_sha256':shared['backend_payload_sha256'],'project_sha256':project_hash,'compiled_sources':sources,'client':shared['client_hashes'],'reference_assets':shared['reference_hashes'],'dependencies':shared['dependencies'],'resources':shared['resources'],'web':web,'limitation':'Build inputs only; no profile, activation, migration or runtime authority.'}
        (ready/RECEIPT).write_bytes(common.canonical(receipt));os.rename(ready,stage)
        print(json.dumps({'prepared':str(stage),'compiled_sources':len(sources),'web_files':len(web),'backend_payload_sha256':shared['backend_payload_sha256']}))
    except BaseException:
        if stage.exists() and not stage.is_symlink():shutil.rmtree(stage)
        raise

if __name__ == '__main__':main()
