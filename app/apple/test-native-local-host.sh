#!/bin/bash
set -euo pipefail
apple_dir="$(cd "$(dirname "$0")" && pwd)"
repo_dir="$(cd "$apple_dir/../.." && pwd)"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Users/lukecampbell/Downloads/Xcode-beta.app/Contents/Developer}"
swift="$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc"
clang="$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/bin/clang"
sdk="$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
output="$(mktemp -d "${TMPDIR:-/tmp}/gaffer-local-host.XXXXXX")"
trap 'rm -rf "$output"' EXIT
# Read-only composed artifact audit; no install, launch or game/account IO.
if [[ "${1:-}" == --composition ]]; then
 [[ "$#" == 2 ]] || exit 2
 python3 - "$repo_dir" "$2" <<'PY_COMPOSITION'
from pathlib import Path
import json,hashlib,importlib.util,subprocess,sys,plistlib
sys.dont_write_bytecode=True
repo=Path(sys.argv[1]).resolve();app=Path(sys.argv[2]).resolve()
assert app.name=='TheGaffer.app' and app.is_dir()
script=repo/'app/tools/generate_local_rule_manifest.py'
spec=importlib.util.spec_from_file_location('local_rule_builder',script);g=importlib.util.module_from_spec(spec);spec.loader.exec_module(g)
project=repo/'app/apple/TheGaffer.xcodeproj/project.pbxproj';inputs=repo/'app/apple/LocalRulesInputs.xcfilelist'
expected=g.generate(repo,inputs,project);actual=(app/'LocalRules-v1.json').read_bytes();assert expected==actual
manifest=json.loads(actual);selected=g.selected_sources(repo,project)
assert len(selected)==76 and len(manifest['payload']['sources'])==77
assert all(p.startswith(('app/apple/LocalGameEngine/','app/apple/LocalController/')) or (p.startswith('app/apple/TheGaffer/Local') and Path(p).name in {'LocalAppleAuthorization.swift','LocalNativeIdentity.swift','LocalNativeConnection.swift','LocalBridgeRequest.swift','LocalGameWebBridge.swift','LocalGameStoragePolicy.swift','LocalRuleManifest.swift','LocalProtectedOpen.c'}) or p in {'app/apple/TheGaffer/TheGafferApp.swift','app/apple/LocalNextFriendly012/LocalNextFriendly.swift'} for p in selected)
root=(repo/'app/apple/TheGaffer/TheGafferApp.swift').read_text()
assert root.count('LocalNativeConnection()')==1 and 'markerStore:' not in root
assert 'guard scenePhase == .active' in root and 'local-development-mode-badge' in root
assert 'does not use Apple authorization' in root and 'does not prove device protection' in root
assert all(x not in root for x in ['SessionBroker(', 'ReadOnlyWebBridge(', 'SignedAppleSimulatorFixture(', 'http://', 'https://'])
bridge=(repo/'app/apple/TheGaffer/LocalGameWebBridge.swift').read_text();assert "connect-src 'none'" in bridge and "url.scheme == \"gaffer\"" in bridge
objects=json.loads(subprocess.check_output(['plutil','-convert','json','-o','-',str(project)]))['objects']
target=next(v for v in objects.values() if v.get('isa')=='PBXNativeTarget' and v.get('name')=='TheGaffer')
phases=[objects[k] for k in target['buildPhases']]
assert phases[0]['isa']=='PBXShellScriptBuildPhase' and 'rm -f' in phases[0]['shellScript'] and 'prepare-apple.sh' in phases[0]['shellScript']
assert phases[-1]['isa']=='PBXShellScriptBuildPhase' and 'generate_local_rule_manifest.py' in phases[-1]['shellScript']
assert next(i for i,p in enumerate(phases) if p['isa']=='PBXResourcesBuildPhase')<len(phases)-1
for configuration in objects[target['buildConfigurationList']]['buildConfigurations']:
 settings=objects[configuration]['buildSettings'];assert settings['SWIFT_OBJC_BRIDGING_HEADER']=='TheGaffer/LocalProtectedOpen.h' and settings['CODE_SIGN_ENTITLEMENTS']=='TheGaffer/TheGaffer.entitlements'
for name,(path,sha) in g.RESOURCES.items():assert hashlib.sha256((app/Path(path).name).read_bytes()).hexdigest()==sha
files=lambda root:{p.relative_to(root).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(root.rglob('*')) if p.is_file()}
web=files(app/'Web');assert web and web==files(repo/'app/apple/Web')==files(repo/'app/client/dist')
info=plistlib.loads((app/'Info.plist').read_bytes());assert info['CFBundleIdentifier']=='uk.co.thegafferfootballgame.preview' and info['CFBundleExecutable']=='TheGaffer'
assert info['DTPlatformName']=='iphonesimulator'
launcher=app/info['CFBundleExecutable'];assert 'Mach-O' in subprocess.check_output(['/usr/bin/file','-b',str(launcher)],text=True)
native={p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in [launcher,*sorted(app.glob('*.dylib'))]}
assert 'TheGaffer.debug.dylib' in native
print(json.dumps({'result':'PASS','compiled_local_sources':len(selected),'source_header_pins':len(manifest['payload']['sources']),'resources':manifest['payload']['resources'],'rule_manifest_sha256':hashlib.sha256(actual).hexdigest(),'rule_binding':manifest['sha256'],'web_file_count':len(web),'web_sha256':web,'native_sha256':native,'info_sha256':hashlib.sha256((app/'Info.plist').read_bytes()).hexdigest(),'limits':'Unsigned build/source/bundle audit only; no install/WK/Apple/Keychain/phone protection/runtime proof'},indent=2))
PY_COMPOSITION
 exit 0
fi
# Pure guarded policy test only: no app install/relaunch or account/provider/store IO.
if [[ "${1:-}" == --development-identity ]]; then
 [[ "$#" == 2 && "$2" =~ ^[A-Fa-f0-9-]{36}$ ]] || exit 2
 ios_sdk="$DEVELOPER_DIR/Platforms/iPhoneSimulator.platform/Developer/SDKs/iPhoneSimulator.sdk"
 "$swift" -D DEBUG -parse-as-library -swift-version 5 -target arm64-apple-ios17.0-simulator -sdk "$ios_sdk" -module-cache-path "$output/module-cache" \
  "$apple_dir/LocalGameEngine/LocalJSONValue.swift" "$apple_dir/TheGaffer/LocalNativeIdentity.swift" "$apple_dir/LocalHostTests/LocalDevelopmentIdentityTests.swift" -o "$output/development-identity-tests"
 /usr/bin/codesign --force --sign - "$output/development-identity-tests"
 SIMCTL_CHILD_GAFFER_LOCAL_SIMULATOR_DEVELOPMENT=1 "$DEVELOPER_DIR/usr/bin/simctl" spawn "$2" "$output/development-identity-tests"
 exit 0
fi
if [[ "${1:-}" == --bridge || "${1:-}" == --bridge-mapping || "${1:-}" == --bridge-marker || "${1:-}" == --bridge-bootstrap || "${1:-}" == --bridge-next ]]; then
 [[ "$#" == 1 ]] || exit 2
 core=("$apple_dir"/LocalGameEngine/*.swift "$apple_dir"/LocalGameEngine/{Compatibility,Spatial,FirstFriendly,Projection,LocalStore}/*.swift "$apple_dir"/LocalController/*.swift "$apple_dir/LocalNextFriendly012/LocalNextFriendly.swift")
 host=(); for name in LocalNativeIdentity LocalAppleAuthorization LocalGameStoragePolicy LocalRuleManifest LocalBridgeRequest LocalGameWebBridge LocalNativeConnection; do host+=("$apple_dir/TheGaffer/$name.swift"); done
 "$clang" -c -target arm64-apple-macosx14.0 -isysroot "$sdk" "$apple_dir/TheGaffer/LocalProtectedOpen.c" -o "$output/protected.o"
 "$swift" -swift-version 5 -parse-as-library -sdk "$sdk" -target arm64-apple-macosx14.0 -module-cache-path "$output/module-cache" -import-objc-header "$apple_dir/TheGaffer/LocalProtectedOpen.h" "${core[@]}" "${host[@]}" "$apple_dir/LocalHostTests/LocalBridgeTests.swift" "$output/protected.o" -o "$output/bridge-tests"
 python3 - "$repo_dir/app/client/e2e/fixtures/local-controller-public.json" "$output/mapping-views.json" <<'PY_CAPTURE'
import json,hashlib,sys
raw=open(sys.argv[1],'rb').read();sha=hashlib.sha256(raw).hexdigest()
assert sha=='f1c29931334f1873153fad52e02072ca0ea12e35e88861ece929622977e5b879'
captured=json.loads(raw);views={}
for case in captured['cases']:
 kind=case['reply']['kind']
 if kind in ('library','snapshot','advice') and kind not in views:views[kind]=case
assert set(views)=={'library','snapshot','advice'}
with open(sys.argv[2],'w') as target:json.dump({'source_sha256':sha,'views':views},target,separators=(',',':'),ensure_ascii=False)
PY_CAPTURE
 if [[ "$1" == --bridge-bootstrap || "$1" == --bridge ]]; then
  "$output/bridge-tests" "$apple_dir/LocalGameEngine/Resources/next-world-v1.json" "$apple_dir/LocalGameEngine/Resources/countries-v1.json" "${GAFFER_LOCAL_BRIDGE_CONTRACT:-$repo_dir/docs/contracts/local-controller010/joint-bridge-contract.json}" "$output/mapping-views.json" export-bootstrap "$output/native-bootstrap.js"
  (cd "$repo_dir/app/client" && GAFFER_NATIVE_INJECTION_SOURCE="$output/native-bootstrap.js" ./node_modules/.bin/vitest run src/platform/localGamePlatform.test.ts -t 'accepts actual generated native bootstrap through actual client guard')
 fi
 mode=all; if [[ "$1" == --bridge-mapping ]]; then mode=mapping; elif [[ "$1" == --bridge-marker ]]; then mode=marker; elif [[ "$1" == --bridge-bootstrap ]]; then mode=bootstrap; elif [[ "$1" == --bridge-next ]]; then mode=next; fi
 "$output/bridge-tests" "$apple_dir/LocalGameEngine/Resources/next-world-v1.json" "$apple_dir/LocalGameEngine/Resources/countries-v1.json" "${GAFFER_LOCAL_BRIDGE_CONTRACT:-$repo_dir/docs/contracts/local-controller010/joint-bridge-contract.json}" "$output/mapping-views.json" "$mode"
 for destination in 'iPhoneSimulator arm64-apple-ios17.0-simulator' 'iPhoneOS arm64-apple-ios17.0'; do
  read -r platform target <<< "$destination"
  ios_sdk="$DEVELOPER_DIR/Platforms/$platform.platform/Developer/SDKs/$platform.sdk"
  flags=(); if [[ "$platform" == iPhoneSimulator ]]; then flags=(-D DEBUG); fi
  "$swift" -typecheck -swift-version 5 ${flags[@]+"${flags[@]}"} -sdk "$ios_sdk" -target "$target" -module-cache-path "$output/module-cache-$platform" -import-objc-header "$apple_dir/TheGaffer/LocalProtectedOpen.h" "${core[@]}" "${host[@]}"
 done
 printf '%s\n' 'PASS bridge full core/seven-host Mac14 + iOS17 DEBUGsim/Release-device SDK graph; no app/runtime acceptance'
 exit 0
fi
[[ "$#" == 0 ]] || exit 2
python3 - "$repo_dir" "$output" <<'PY'
from pathlib import Path
import importlib.util,json,subprocess,sys,shutil
sys.dont_write_bytecode=True
repo,work=map(Path,sys.argv[1:]);script=repo/'app/tools/generate_local_rule_manifest.py'
spec=importlib.util.spec_from_file_location('rule_builder',script);m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
r=(work/'fixture').resolve();a=r/'app/apple';a.mkdir(parents=True)
(a/'Rule.swift').write_text('enum ActualBuildFixtureRule { static let value = 1 }\n')
for _,(path,_) in m.RESOURCES.items():
 dest=r/path;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(repo/path,dest)
inputs=a/'Inputs.xcfilelist';inputs.write_text('$(SRCROOT)/Rule.swift\n'+'\n'.join('$(SRCROOT)/'+p.split('app/apple/')[1] for p,_ in m.RESOURCES.values())+'\n')
objects={'project':{'isa':'PBXProject','mainGroup':'group','targets':['target']},'group':{'isa':'PBXGroup','children':['file'],'sourceTree':'<group>'},'file':{'isa':'PBXFileReference','path':'Rule.swift','sourceTree':'SOURCE_ROOT'},'target':{'isa':'PBXNativeTarget','name':'TheGaffer','buildPhases':['sources']},'sources':{'isa':'PBXSourcesBuildPhase','files':['build']},'build':{'isa':'PBXBuildFile','fileRef':'file'}}
project=a/'Test.xcodeproj/project.pbxproj';project.parent.mkdir();project.write_text(json.dumps({'rootObject':'project','objects':objects}))
first=m.generate(r,inputs,project);assert m.generate(r,inputs,project)==first
(a/'Rule.swift').write_text('enum ActualBuildFixtureRule { static let value = 2 }\n');assert m.generate(r,inputs,project)!=first
second=m.generate(r,inputs,project)
(a/'Extra.swift').write_text('enum UnlistedRule {}\n');objects['extra']={'isa':'PBXFileReference','path':'Extra.swift','sourceTree':'SOURCE_ROOT'};objects['group']['children'].append('extra');objects['buildextra']={'isa':'PBXBuildFile','fileRef':'extra'};objects['sources']['files'].append('buildextra');project.write_text(json.dumps({'rootObject':'project','objects':objects}))
try:m.generate(r,inputs,project);raise AssertionError('unlisted compiled rule accepted')
except ValueError:pass
out=work/'generated/LocalRules-v1.json';bundle=work/'bundle/LocalRules-v1.json';out.parent.mkdir();bundle.parent.mkdir();out.write_bytes(second);bundle.write_bytes(second)
result=subprocess.run([sys.executable,str(script),'--repo',str(r),'--inputs',str(inputs),'--project',str(project),'--output',str(out),'--bundle-output',str(bundle)],capture_output=True)
assert result.returncode!=0 and not out.exists() and not bundle.exists()
objects['sources']['files'].remove('buildextra');project.write_text(json.dumps({'rootObject':'project','objects':objects}))
command=[sys.executable,str(script),'--repo',str(r),'--inputs',str(inputs),'--project',str(project),'--output',str(out),'--bundle-output',str(bundle)]
assert subprocess.run(command,capture_output=True).returncode==0 and out.read_bytes()==bundle.read_bytes()==second
resource=r/m.RESOURCES['countries'][0];resource.write_bytes(b'wrong')
assert subprocess.run(command,capture_output=True).returncode!=0 and not out.exists() and not bundle.exists()
shutil.copyfile(repo/m.RESOURCES['countries'][0],resource)
(a/'Rule.swift').unlink();assert subprocess.run(command,capture_output=True).returncode!=0
(a/'Rule.swift').write_text('enum ActualBuildFixtureRule { static let value = 2 }\n')
assert subprocess.run(command,capture_output=True).returncode==0
(work/'runtime-manifest.json').write_bytes(out.read_bytes());shutil.rmtree(r)
print('PASS Host011 build-rule generator 8 controls; synthetic build topology, actual pinned resources')
PY
"$clang" -c -target arm64-apple-macosx14.0 -isysroot "$sdk" "$apple_dir/TheGaffer/LocalProtectedOpen.c" -o "$output/protected.o"
"$swift" -swift-version 5 -parse-as-library -sdk "$sdk" -target arm64-apple-macosx14.0 -import-objc-header "$apple_dir/TheGaffer/LocalProtectedOpen.h" \
 "$apple_dir"/LocalGameEngine/*.swift "$apple_dir"/LocalGameEngine/{Compatibility,Spatial,FirstFriendly,Projection,LocalStore}/*.swift "$apple_dir"/LocalController/*.swift "$apple_dir/LocalNextFriendly012/LocalNextFriendly.swift" \
 "$apple_dir/TheGaffer/LocalNativeIdentity.swift" "$apple_dir/TheGaffer/LocalAppleAuthorization.swift" "$apple_dir/TheGaffer/LocalGameStoragePolicy.swift" "$apple_dir/TheGaffer/LocalRuleManifest.swift" \
 "$apple_dir/LocalHostTests/LocalHostPolicyTests.swift" "$output/protected.o" -o "$output/policy-tests"
"$output/policy-tests" "$output/runtime-manifest.json"
for destination in 'iPhoneSimulator arm64-apple-ios17.0-simulator' 'iPhoneOS arm64-apple-ios17.0'; do
 read -r platform target <<< "$destination"
 ios_sdk="$DEVELOPER_DIR/Platforms/$platform.platform/Developer/SDKs/$platform.sdk"
 flags=(); if [[ "$platform" == iPhoneSimulator ]]; then flags=(-D DEBUG); fi
 "$clang" -fsyntax-only -target "$target" -isysroot "$ios_sdk" "$apple_dir/TheGaffer/LocalProtectedOpen.c"
 "$swift" -typecheck -swift-version 5 ${flags[@]+"${flags[@]}"} -sdk "$ios_sdk" -target "$target" -import-objc-header "$apple_dir/TheGaffer/LocalProtectedOpen.h" \
  "$apple_dir"/LocalGameEngine/*.swift "$apple_dir"/LocalGameEngine/{Compatibility,Spatial,FirstFriendly,Projection,LocalStore}/*.swift "$apple_dir"/LocalController/*.swift "$apple_dir/LocalNextFriendly012/LocalNextFriendly.swift" \
  "$apple_dir/TheGaffer/LocalNativeIdentity.swift" "$apple_dir/TheGaffer/LocalAppleAuthorization.swift" "$apple_dir/TheGaffer/LocalGameStoragePolicy.swift" "$apple_dir/TheGaffer/LocalRuleManifest.swift"
done
printf '%s\n' 'PASS Host011 iOS DEBUG simulator + Release device source/C ABI typechecks; no protection runtime claim'
