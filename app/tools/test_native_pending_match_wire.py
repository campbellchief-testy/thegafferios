"""Guarded actual Foundation/Security pending-match HTTP and process proof; no UI."""
import argparse
import copy
import hashlib
import json
import os
from pathlib import Path
import secrets
import signal
import subprocess
import sys
import tempfile

from native_pending_match_relay import PendingMatchRelay
from test_signed_apple_wire import clean_process_group, read_line

FINANCIAL_TABLES = ['credit_wallets', 'credit_ledger', 'careers', 'career_snapshots', 'career_heads']
MODULES = ['NativeSession', 'NativeAppleAuth', 'NativeAppleSession', 'NativeAppleFixture', 'NativeJournal', 'NativeLoadFlow', 'NativeLoadPort', 'NativeCareerLoadBridge', 'NativeFirstFriendly', 'NativeCommandAdmission', 'NativeFirstFriendlyBridge', 'NativeJourneyContinuation', 'NativeWeeklyAccounts', 'NativeWeeklyBridge', 'NativeClubDecisions', 'NativeDecisionBridge', 'NativePendingMatchWireTests']


def require(value):
    if not value:
        raise RuntimeError('controlled assertion failed')


def hashes(paths, root):
    return {str(path.relative_to(root)): hashlib.sha256(path.read_bytes()).hexdigest() for path in sorted(paths)}


def business(effect):
    return {name: effect['rows_sha256'][name] for name in FINANCIAL_TABLES}


def run_case(name, backend, app, binary, output, upstream_port, relay_port):
    output.mkdir()
    fixture = probe = relay = None
    read_fd = write_fd = None
    stage = 'fixture-start'
    events, snapshots, processes = [], [], []
    password = secrets.token_urlsafe(32)
    key = None
    identity = operation = digest = submission = last_journal = None
    observed_report = None
    try:
        read_fd, write_fd = os.pipe()
        environment = dict(os.environ, PYTHONDONTWRITEBYTECODE='1', GAFFER_APPLE_FIXTURE_KEY_FD=str(write_fd), GAFFER_PROBE_PASSWORD=password)
        fixture = subprocess.Popen([sys.executable, 'web/tools/test_real_session.py', '--serve-apple-native', '--journey-fixture', 'FIX-J02-v1', '--port', str(upstream_port), '--fixture-config', str(output / 'public-config.json'), '--fixture-evidence', str(output / 'backend.json')], cwd=backend, env=environment, pass_fds=(write_fd,), stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, bufsize=0, start_new_session=True)
        os.close(write_fd);write_fd = None
        with os.fdopen(read_fd, 'rb', buffering=0) as private:
            read_fd = None;key = read_line(private, 90).removesuffix(b'\n').decode('ascii')
        require(512 <= len(key) <= 8192)
        require(json.loads(read_line(fixture.stdout, 30))['event'] == 'native-apple-fixture-ready')
        config = json.loads((output / 'public-config.json').read_text())
        require(config['application_base'] == f'http://127.0.0.1:{upstream_port}/' and config['journey_fixture'] == 'FIX-J02-v1' and config['opening_version'] == 2)
        relay = PendingMatchRelay(config['application_base'], relay_port, name)

        def snapshot(label):
            fixture.stdin.write(b'snapshot\n');fixture.stdin.flush()
            require(json.loads(read_line(fixture.stdout, 30))['event'] == 'native-apple-fixture-snapshot')
            value = json.loads((output / 'backend.json').read_text())['backend_effects']
            snapshots.append({'label': label, 'effect': value})
            return value

        baseline = snapshot('before-auth')
        require(baseline['grants'] == [] and baseline['careers'] == [])
        selection = json.loads((app / 'client/e2e/fixtures/native-match-public.json').read_text())['selection']
        with tempfile.TemporaryDirectory(prefix='gaffer-pending-match-journal-') as journal:
            phases = ['start', 'negative', 'negative'] if name == 'before-forward' else ['start', 'observe', 'recover']
            post_load = committed = None
            for number, phase in enumerate(phases):
                stage = phase
                environment = dict(os.environ, GAFFER_NATIVE_BASE=relay.base, GAFFER_NATIVE_COOKIE_NAME=config['session_cookie_name'], GAFFER_NATIVE_APPLE_FIXTURE_MODE=config['fixture_mode'], GAFFER_NATIVE_APPLE_FIXTURE_SUBJECT=config['fixture_subject'], GAFFER_NATIVE_APPLE_FIXTURE_KID=config['fixture_kid'], GAFFER_NATIVE_APPLE_FIXTURE_PRIVATE_KEY_DER=key, GAFFER_PROBE_PASSWORD=password, GAFFER_PENDING_JOURNAL=journal, GAFFER_PENDING_PHASE=phase, GAFFER_PENDING_SELECTION=json.dumps(selection, separators=(',', ':')))
                probe = subprocess.Popen([str(binary)], env=environment, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, bufsize=0, start_new_session=True)
                del environment
                markers = []
                complete = killed = False
                while True:
                    event = json.loads(read_line(probe.stdout, 180))
                    label = event.get('event')
                    if label == 'failed':
                        events.append({'process': number, 'phase': phase, 'event': 'failed', 'code': 'controlled_native_probe_failed', 'stage': event.get('stage') if event.get('stage') in ['configuration', 'signed-authentication', 'single-owned-load', 'original-match-dispatch', 'same-scope-startup', 'public-not-observed', 'restart-before-new-check', 'explicit-public-observation', 'latest-observation-faults', 'view-and-account-isolation', 'explicit-latest-acknowledgement'] else 'unknown'})
                    require(label in ['identity_ready', 'load_confirmed', 'operation_minted', 'dispatch_unknown', 'startup_unknown', 'receipt_observed', 'arm_receipt_fault', 'outsider_verified', 'before_explicit_ack', 'phase_complete'])
                    markers.append(label);events.append({'process': number, 'phase': phase, **event})
                    if label == 'identity_ready':
                        require(type(event['account_id']) is int and 0 < event['account_id'] <= 9007199254740991 and type(event['career_id']) is int and 0 < event['career_id'] <= 9007199254740991)
                        current = (event['account_id'], event['career_id'])
                        if identity is None:
                            identity = current
                        require(identity == current and event['balance'] == (500 if phase == 'start' else 499))
                        relay.policy.bind(event['career_id'])
                    elif label == 'load_confirmed':
                        require(phase == 'start' and event['version'] == 2 and event['balance'] == 499)
                        post_load = snapshot('after-one-load')
                        require(post_load['balance'] == 499 and post_load['grants'] == [{'amount': 500, 'balance_after': 500}] and post_load['careers'] == [{'id': identity[1], 'version': 2}])
                    elif label == 'operation_minted':
                        require(phase == 'start' and operation is None and event['account_id'] == identity[0] and event['career_id'] == identity[1] and event['expected_version'] == 2)
                        operation = event['operation_id'];relay.policy.arm(operation)
                    elif label in ['dispatch_unknown', 'startup_unknown', 'receipt_observed', 'before_explicit_ack']:
                        require(event['operation_id'] == operation and event['expected_version'] == 2 and event['acknowledged'] is False)
                        if digest is None:
                            digest, submission = event['intent_sha256'], event['submission_sha256']
                        require(event['intent_sha256'] == digest and event['submission_sha256'] == submission)
                        if label == 'startup_unknown':
                            require(last_journal == event['journal_sha256'])
                        last_journal = event['journal_sha256']
                        if label == 'receipt_observed':
                            observed_report = event['report_identity_sha256']
                        if label in ['dispatch_unknown', 'receipt_observed']:
                            require((phase == 'start' and label == 'dispatch_unknown') or (phase == 'observe' and label == 'receipt_observed'))
                            effect = snapshot(label)
                            if name == 'after-commit':
                                require(effect['careers'] == [{'id': identity[1], 'version': 3}])
                                require(all(effect['rows_sha256'][table] == post_load['rows_sha256'][table] for table in ['credit_wallets', 'credit_ledger']))
                                if committed is None:
                                    committed = effect
                                else:
                                    require(business(effect) == business(committed))
                            else:
                                require(business(effect) == business(post_load))
                            os.kill(probe.pid, signal.SIGKILL);require(probe.wait(timeout=10) == -signal.SIGKILL);killed = True;break
                    elif label == 'arm_receipt_fault':
                        require(phase == 'recover');relay.inject_receipt(event['mode'])
                    elif label == 'outsider_verified':
                        require(phase == 'recover' and event['owner_account_id'] == identity[0] and type(event['account_id']) is int and event['account_id'] > 0 and event['account_id'] != identity[0])
                    elif label == 'phase_complete':
                        require(event['result'] == 'PASS' and event['phase'] == phase and phase in ['negative', 'recover'] and event['balance'] == 499)
                        pending = event['pending'];require(pending['operation_id'] == operation and pending['intent_sha256'] == digest and pending['submission_sha256'] == submission and pending['expected_version'] == 2 and pending['acknowledged'] is (phase == 'recover'))
                        last_journal = pending['journal_sha256']
                        if phase == 'recover':
                            require(event['report_identity_sha256'] == observed_report)
                        require(probe.wait(timeout=10) == 0);complete = True;break
                    probe.stdin.write(b'continue\n');probe.stdin.flush()
                require(killed != complete)
                require(markers[0] == 'identity_ready')
                if phase == 'recover':
                    require(markers == ['identity_ready', 'startup_unknown', 'arm_receipt_fault', 'arm_receipt_fault', 'outsider_verified', 'before_explicit_ack', 'phase_complete'])
                elif phase == 'negative':
                    require(markers == ['identity_ready', 'startup_unknown', 'phase_complete'])
                elif phase == 'start':
                    require(markers == ['identity_ready', 'load_confirmed', 'operation_minted', 'dispatch_unknown'])
                else:
                    require(markers == ['identity_ready', 'startup_unknown', 'receipt_observed'])
                processes.append({'phase': phase, 'pid': probe.pid, 'exit': probe.returncode, 'markers': markers})
                clean_process_group(probe);probe = None
                effect = snapshot('after-' + phase + '-' + str(number))
                require(effect['balance'] == 499 and effect['grants'] == [{'amount': 500, 'balance_after': 500}])
                if name == 'before-forward':
                    require(effect['careers'] == [{'id': identity[1], 'version': 2}] and business(effect) == business(post_load))
                else:
                    require(effect['careers'] == [{'id': identity[1], 'version': 3}] and business(effect) == business(committed))
            wire = relay.snapshot();counts = wire['counts']
            require(counts['match_attempts'] == 1 and counts['match_forwards'] == (0 if name == 'before-forward' else 1) and counts['match_drops'] == 1 and counts['load_attempts'] == 1 and counts['load_forwards'] == 1 and counts['unexpected_resends'] == 0)
            require(counts['withheld_bytes'] == 0 if name == 'before-forward' else counts['withheld_bytes'] > 0)
            require(not any(call['label'] == 'denied' or call.get('relay_error') for call in wire['calls']))
            match = [call for call in wire['calls'] if call['label'] == 'match'];require(len(match) == 1 and match[0]['drop'] == name and match[0]['body_sha256'] == submission)
            require(match[0]['status'] == (None if name == 'before-forward' else 200))
            require(sum(bool(call.get('injected')) for call in wire['calls']) == (0 if name == 'before-forward' else 2))
            report = {'result': 'PASS', 'scenario': name, 'processes': processes, 'events': events, 'wire': wire, 'private_effect_snapshots': snapshots, 'identity': {'account_id': identity[0], 'career_id': identity[1]}, 'operation_id': operation, 'intent_sha256': digest, 'submission_sha256': submission, 'limits': 'Fresh signed reauthentication and memory store; not Keychain/UI/live Apple. Before-forward remains unresolved. Private hashes are effects only; only public receipt authorizes recovery.'}
        relay.close();relay = None
        stage = 'clean-fixture-exit'
        fixture.stdin.write(b'stop\n');fixture.stdin.flush();require(fixture.wait(timeout=15) == 0)
        clean_process_group(fixture);fixture = None
        (output / 'result.json').write_text(json.dumps(report, indent=2) + '\n')
        return report
    except BaseException:
        (output / 'failed.json').write_text(json.dumps({'result': 'FAIL', 'stage': stage, 'events': events, 'processes': processes, 'wire': relay.snapshot() if relay else None, 'private_effect_snapshots': snapshots}, indent=2) + '\n')
        raise
    finally:
        for descriptor in [read_fd, write_fd]:
            if descriptor is not None:
                os.close(descriptor)
        clean_process_group(probe)
        try:
            if fixture is not None:
                try:
                    fixture.stdin.write(b'stop\n');fixture.stdin.flush();fixture.wait(timeout=10)
                except (OSError, subprocess.TimeoutExpired):
                    pass
                clean_process_group(fixture)
        finally:
            if relay is not None:
                relay.close()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--backend', type=Path, required=True)
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--first-port', type=int, default=18831)
    args = parser.parse_args()
    if not 1024 <= args.first_port <= 65532 or any(port in [18801, 18817] for port in range(args.first_port, args.first_port + 4)):
        parser.error('four unused isolated loopback ports required')
    app = Path(__file__).resolve().parents[1];backend = args.backend.resolve();output = args.evidence.resolve()
    stage = 'source-guards'
    compiler = None
    previous = signal.signal(signal.SIGTERM, lambda *_: (_ for _ in ()).throw(KeyboardInterrupt()))
    try:
        require(backend != Path('/Users/lukecampbell/GitHub/thegafferweb') and not subprocess.check_output(['git', '-C', str(backend), 'status', '--porcelain', '--untracked-files=no'], text=True))
        revision = subprocess.check_output(['git', '-C', str(backend), 'rev-parse', 'HEAD'], text=True).strip();require(revision.startswith('13be5b8'))
        output.mkdir(parents=True, exist_ok=False)
        native_paths = [p for module in MODULES for p in (app / 'apple' / module).glob('*.swift')]
        native_paths += [app / 'apple/test-native-pending-match-wire.sh', app / 'client/e2e/fixtures/native-match-public.json', app / 'tools/test_signed_apple_wire.py'] + list((app / 'tools').glob('*pending_match*.py'))
        native_hashes = hashes(native_paths, app)
        tracked = subprocess.check_output(['git', '-C', str(backend), 'ls-files', 'web/backend/app', 'web/backend/routes', 'web/backend/bootstrap', 'web/backend/tests/Support', 'web/tools', 'web/backend/resources/game-data', 'web/backend/composer.lock'], text=True).splitlines()
        backend_paths = [backend / p for p in tracked if (backend / p).is_file()]
        backend_hashes = hashes(backend_paths, backend)
        loader = r'$loader=require $argv[1]; echo $loader->findFile("App\\Application\\Careers\\NextFriendlyAdmission");'
        resolved = subprocess.check_output(['php', '-r', loader, str(backend / 'web/backend/vendor/autoload.php')], text=True, stderr=subprocess.DEVNULL)
        require(Path(resolved).resolve() == backend / 'web/backend/app/Application/Careers/NextFriendlyAdmission.php')
        stage = 'compile'
        with tempfile.TemporaryDirectory(prefix='gaffer-pending-match-binary-') as build:
            binary = Path(build) / 'pending-match-probe'
            with (output / 'compile.log').open('w') as log:
                compiler = subprocess.Popen(['sh', str(app / 'apple/test-native-pending-match-wire.sh'), '--compile-only', str(binary)], stdout=log, stderr=subprocess.STDOUT, start_new_session=True)
                require(compiler.wait(timeout=90) == 0)
                clean_process_group(compiler);compiler = None
            binary_hash = hashlib.sha256(binary.read_bytes()).hexdigest()
            results = []
            for index, name in enumerate(['before-forward', 'after-commit']):
                stage = name
                results.append(run_case(name, backend, app, binary, output / name, args.first_port + index * 2, args.first_port + index * 2 + 1))
        require(native_hashes == hashes(native_paths, app) and backend_hashes == hashes(backend_paths, backend))
        require(subprocess.check_output(['git', '-C', str(backend), 'rev-parse', 'HEAD'], text=True).strip() == revision)
        source = {'native_revision': subprocess.check_output(['git', '-C', str(app), 'rev-parse', 'HEAD'], text=True).strip(), 'native_sha256': native_hashes, 'backend_revision': revision, 'backend_sha256': backend_hashes, 'binary_sha256': binary_hash}
        (output / 'source.json').write_text(json.dumps(source, indent=2) + '\n')
        result = {'result': 'PASS', 'scenarios': 2, 'processes': sum(len(r['processes']) for r in results), 'actual_SIGKILLs': 3, 'same_pending_key_no_retry': True, 'limits': 'Headless Foundation/Security and fresh authentication; no app UI/Keychain/live Apple/device or physical power-loss acceptance.'}
        (output / 'result.json').write_text(json.dumps(result, indent=2) + '\n');print(json.dumps(result));return 0
    except (Exception, KeyboardInterrupt):
        print(json.dumps({'result': 'FAIL', 'stage': stage, 'code': 'controlled_pending_wire_failed'}));return 1
    finally:
        clean_process_group(compiler);signal.signal(signal.SIGTERM, previous)


if __name__ == '__main__':
    sys.exit(main())
