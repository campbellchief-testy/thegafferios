"""Run signed native registration, load and first-friendly HTTP; no GUI/real Apple."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import selectors
import signal
import subprocess
import sys
import tempfile


def read_line(stream, timeout):
    with selectors.DefaultSelector() as selector:
        selector.register(stream, selectors.EVENT_READ)
        if not selector.select(timeout):
            raise RuntimeError('private fixture timed out')
        line = stream.readline(16385)
        if not line or len(line) > 16384:
            raise RuntimeError('invalid private fixture reply')
        return line


def clean_process_group(process):
    if process is None:
        return
    # Each process owns a new session. Clean descendants even if their leader exited.
    for sig in (signal.SIGTERM, signal.SIGKILL):
        try:
            os.killpg(process.pid, sig)
        except ProcessLookupError:
            pass
        if sig == signal.SIGTERM:
            try:
                process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                pass
    process.wait()


def interrupt(_signal, _frame):
    raise KeyboardInterrupt


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--backend', type=Path, required=True, help='Isolated backend repository root')
    parser.add_argument('--evidence', type=Path, required=True, help='New evidence directory')
    parser.add_argument('--port', type=int, default=18775)
    parser.add_argument('--journey-fixture', choices=['FIX-J02-v1'])
    parser.add_argument('--next-friendly', action='store_true', help='Explicit second cycle; requires FIX-J02')
    parser.add_argument('--third-friendly', action='store_true', help='Explicit third cycle; requires FIX-J02 and includes the second cycle')
    parser.add_argument('--offer-review-fourth', action='store_true', help='Explicit native KeepOpen review and fourth cycle; requires FIX-J02 and the paired reviewed native source')
    args = parser.parse_args()
    if not 1024 <= args.port <= 65535:
        parser.error('Use an unprivileged loopback port')
    if (args.next_friendly or args.third_friendly or args.offer_review_fourth) and not args.journey_fixture:
        parser.error('Optional next/third/offer-review-fourth requires --journey-fixture FIX-J02-v1')
    second_cycle = args.next_friendly or args.third_friendly or args.offer_review_fourth
    third_cycle = args.third_friendly or args.offer_review_fourth
    app = Path(__file__).resolve().parents[1]
    backend = args.backend.resolve()
    evidence = args.evidence.resolve()
    evidence.mkdir(parents=True, exist_ok=False)
    stage = 'compile'
    fixture = probe = compiler = None
    read_fd = write_fd = None
    previous_term = signal.signal(signal.SIGTERM, interrupt)
    try:
        if second_cycle:
            stage = 'second-backend-source'
            if backend == Path('/Users/lukecampbell/GitHub/thegafferweb') or subprocess.check_output(['git', '-C', str(backend), 'status', '--porcelain', '--untracked-files=no'], text=True):
                raise RuntimeError('Use a clean isolated backend')
            next_backend_revision = subprocess.check_output(['git', '-C', str(backend), 'rev-parse', 'HEAD'], text=True).strip()
            if args.offer_review_fourth and (next_backend_revision != '1a49933aa044f568484566f9dcf01495b24c47b7' or subprocess.run(['git', '-C', str(backend), 'symbolic-ref', '-q', 'HEAD'], capture_output=True).returncode != 1):
                raise RuntimeError('Use the pinned detached offer-review/fourth backend before PHP preflight')
            loader = '$loader=require $argv[1]; echo $loader->findFile("App\\\\Application\\\\Careers\\\\NextFriendlyAdmission");'
            php = ['php', '-d', 'memory_limit=512M'] if args.offer_review_fourth else ['php']
            resolved = subprocess.check_output(php + ['-r', loader, str(backend / 'web/backend/vendor/autoload.php')], text=True, stderr=subprocess.DEVNULL)
            if Path(resolved).resolve() != backend / 'web/backend/app/Application/Careers/NextFriendlyAdmission.php':
                raise RuntimeError('Backend dependency map escapes the pinned source')
            third_artifacts = {}
            if third_cycle:
                if not args.offer_review_fourth:
                    if next_backend_revision != '0317b7c74a33a9122daab969e173130aba3d3707' or subprocess.run(['git','-C',str(backend),'symbolic-ref','-q','HEAD'],capture_output=True).returncode != 1:
                        raise RuntimeError('Use the pinned detached third-friendly backend')
                web = backend / 'web'
                if not (web / 'frontend/dist/index.html').is_file() or (web / 'backend/vendor').resolve() != web / 'backend/vendor':
                    raise RuntimeError('Third runtime cache is unavailable')
                lock = json.loads((web / 'backend/composer.lock').read_text())
                installed = json.loads((web / 'backend/vendor/composer/installed.json').read_text())['packages']
                version = lambda package: (package['version'],package.get('source',{}).get('reference'),package.get('dist',{}).get('reference'))
                wanted = {package['name']:version(package) for package in lock['packages']+lock['packages-dev']}
                if len(wanted) != 120 or wanted != {package['name']:version(package) for package in installed}:
                    raise RuntimeError('Third runtime packages do not match the exact lock')
                artifact_paths = [web / 'backend/composer.lock',web / 'backend/vendor/autoload.php',web / 'backend/vendor/composer/installed.json',web / 'backend/vendor/composer/installed.php',*sorted((web / 'backend/vendor/composer').glob('autoload*.php')),*sorted(path for path in (web / 'frontend/dist').rglob('*') if path.is_file())]
                third_artifacts = {str(path.relative_to(web)):hashlib.sha256(path.read_bytes()).hexdigest() for path in artifact_paths}
            if args.offer_review_fourth:
                stage = 'offer-review-runtime-source'
                loader = '$loader=require $argv[1]; echo json_encode([ini_get("memory_limit"),$loader->findFile($argv[2])]);'
                for name in ['NextFriendlyAdmission', 'OfferReviewService', 'OfferReviewReceiptService']:
                    memory, resolved = json.loads(subprocess.check_output(php + ['-r', loader, str(web / 'backend/vendor/autoload.php'), 'App\\Application\\Careers\\' + name], text=True, stderr=subprocess.DEVNULL))
                    if memory != '512M' or Path(resolved).resolve() != web / 'backend/app/Application/Careers' / (name + '.php'):
                        raise RuntimeError('Offer-review PHP memory/autoload binding mismatch')
                if len(installed) != 120:
                    raise RuntimeError('Offer-review physical package count mismatch')
                for package in installed:
                    physical = web / 'backend/vendor/composer' / package['install-path'] if 'install-path' in package else web / 'backend/vendor' / package['name']
                    physical = Path(os.path.abspath(physical))
                    if physical.resolve() != physical or not physical.is_dir() or not physical.is_relative_to(web / 'backend/vendor'):
                        raise RuntimeError('Offer-review package root escapes the physical cache')
                    manifest = physical / 'composer.json'
                    if not manifest.is_file() or json.loads(manifest.read_text()).get('name') != package['name']:
                        raise RuntimeError('Offer-review physical package manifest mismatch')
                    artifact_paths.append(manifest)
                shell_files = sorted(path for path in (web / 'frontend/dist').rglob('*') if path.is_file())
                if len(shell_files) != 5 or any(path.resolve() != path for path in shell_files):
                    raise RuntimeError('Offer-review requires five physical generated shell files')
                artifact_paths = sorted(set(artifact_paths))
                third_artifacts = {str(path.relative_to(web)): hashlib.sha256(path.read_bytes()).hexdigest() for path in artifact_paths}
            stage = 'compile'
        folders = ['NativeSession', 'NativeAppleAuth', 'NativeAppleSession', 'NativeAppleFixture', 'NativeJournal', 'NativeLoadFlow', 'NativeLoadPort', 'NativeCareerLoadBridge', 'NativeFirstFriendly', 'NativeCommandAdmission', 'NativeFirstFriendlyBridge', 'NativeJourneyContinuation', 'NativeWeeklyAccounts', 'NativeWeeklyBridge', 'NativeClubDecisions', 'NativeDecisionBridge', 'NativeAppleWireTests']
        for folder in ['NativeOfferReview', 'NativeOfferReviewBridge']:
            present = bool(list((app / 'apple' / folder).glob('*.swift')))
            if args.offer_review_fourth and not present:
                raise RuntimeError('Pair the reviewed native offer-review commits before compiling')
            if present:
                folders.append(folder)
        selection_fixture = app / 'client/e2e/fixtures/native-match-public.json'
        paths = sorted([p for folder in folders for p in (app / 'apple' / folder).glob('*.swift')] + [app / 'apple/test-native-apple-wire.sh', Path(__file__).resolve(), selection_fixture])
        hashes = {str(p.relative_to(app)): hashlib.sha256(p.read_bytes()).hexdigest() for p in paths}
        match_paths = ['app/Application/Careers/PlayMatchService.php', 'app/Application/Careers/MatchReceiptService.php', 'app/Application/Careers/MatchSummaryService.php', 'app/Application/Careers/SnapshotService.php', 'app/Http/Controllers/Api/V1/MatchController.php', 'app/Http/Controllers/Api/V1/MatchReceiptController.php', 'app/Http/Controllers/Api/V1/MatchSummaryController.php', 'app/Http/Requests/PlayMatchRequest.php', 'app/Http/Requests/KeyedMatchJson.php', 'app/Domain/Football/Match/MatchIntentCanonicalizer.php', 'app/Domain/Football/Match/MatchReportIdentity.php', 'app/Domain/Football/Match/SpatialMatchEngine.php', 'app/Domain/Football/SeasonEngine.php', 'app/Domain/Football/TimelineProjector.php', 'app/Domain/Football/WorldFactory.php', 'app/Domain/Football/MatchEngine.php', 'app/Domain/Football/SeededRandom.php', 'app/Infrastructure/Persistence/SnapshotCodec.php', 'app/Infrastructure/Persistence/SaveMigratorRegistry.php', 'resources/game-data/next-world-v1.json']
        if second_cycle:
            match_paths += ['app/Application/Careers/NextFriendlyAdmission.php', 'app/Domain/Football/Match/FriendlyReportIdentity.php']
        match_hashes = {p: hashlib.sha256((backend / 'web/backend' / p).read_bytes()).hexdigest() for p in match_paths}
        weekly_paths = ['app/Application/Careers/WeeklyAccountsService.php', 'app/Application/Careers/WeeklyAccountsReceiptService.php', 'app/Application/Careers/EconomyService.php', 'app/Domain/Football/WeeklyAccountsIntent.php', 'app/Http/Controllers/Api/V1/WeeklyAccountsController.php', 'app/Http/Requests/WeeklyAccountsRequest.php']
        weekly_hashes = {p: hashlib.sha256((backend / 'web/backend' / p).read_bytes()).hexdigest() for p in weekly_paths}
        decision_paths = ['app/Application/Careers/ClubDecisionService.php', 'app/Application/Careers/ClubDecisionReceiptService.php', 'app/Application/Careers/ClubDecisionConflict.php', 'app/Domain/Football/ClubDecisionIntent.php', 'app/Domain/Football/ClubDecisionProjection.php', 'app/Domain/Football/ContractClock.php', 'app/Domain/Football/LivingCareerEngine.php', 'app/Http/Controllers/Api/V1/ClubDecisionController.php', 'app/Http/Requests/ClubDecisionRequest.php']
        review_paths = ['app/Application/Careers/OfferReviewService.php', 'app/Application/Careers/OfferReviewReceiptService.php', 'app/Application/Careers/OfferReviewConflict.php', 'app/Domain/Football/OfferReviewIntent.php', 'app/Domain/Football/OfferReviewProjection.php', 'app/Http/Controllers/Api/V1/OfferReviewController.php', 'app/Http/Requests/OfferReviewRequest.php', 'routes/web.php', 'composer.json', 'phpunit.xml', '../tools/test_php_test_memory.py', '../tools/test_real_session.py', '../tools/session_probe.php', '../tools/native_apple_fixture.py', '../tools/native_journey_fixture.py', '../contracts/offer-review-intent-vectors.json', '../contracts/fourth-friendly-intent-vectors.json'] if args.offer_review_fourth else []
        review_paths = [str(Path(os.path.normpath('backend/' + p))) for p in review_paths]
        review_hashes = {p: hashlib.sha256((backend / 'web' / p).read_bytes()).hexdigest() for p in review_paths}
        decision_hashes = {p: hashlib.sha256((backend / 'web/backend' / p).read_bytes()).hexdigest() for p in decision_paths}
        with (evidence / 'compile.log').open('w') as log:
            compiler = subprocess.Popen(['sh', str(app / 'apple/test-native-apple-wire.sh'), '--compile-only'], stdout=log, stderr=subprocess.STDOUT, start_new_session=True)
            if compiler.wait(timeout=60) != 0:
                raise RuntimeError('compile failed')
            clean_process_group(compiler)
            compiler = None
        stage = 'fixture-start'
        read_fd, write_fd = os.pipe()
        environment = dict(os.environ, PYTHONDONTWRITEBYTECODE='1', GAFFER_APPLE_FIXTURE_KEY_FD=str(write_fd))
        config_path = evidence / 'public-config.json'
        backend_evidence = evidence / 'backend.json'
        fixture_command = [sys.executable, 'web/tools/test_real_session.py', '--serve-apple-native', '--port', str(args.port), '--fixture-config', str(config_path), '--fixture-evidence', str(backend_evidence)]
        if args.journey_fixture:
            fixture_command += ['--journey-fixture', args.journey_fixture]
        fixture = subprocess.Popen(fixture_command, cwd=backend, env=environment, pass_fds=(write_fd,), stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, bufsize=0, start_new_session=True)
        os.close(write_fd)
        write_fd = None
        with os.fdopen(read_fd, 'rb', buffering=0) as private:
            read_fd = None
            key = read_line(private, 45).strip().decode('ascii')
        if not 512 <= len(key) <= 8192:
            raise RuntimeError('invalid private key boundary')
        ready = json.loads(read_line(fixture.stdout, 15))
        if ready.get('event') != 'native-apple-fixture-ready':
            raise RuntimeError('fixture not ready')
        configuration = json.loads(config_path.read_text())
        stage = 'native-wire'
        with tempfile.TemporaryDirectory(prefix='gaffer-apple-wire-journal-') as journal:
            selection = json.loads(selection_fixture.read_text())['selection']
            environment = dict(os.environ, GAFFER_NATIVE_BASE=configuration['application_base'], GAFFER_NATIVE_COOKIE_NAME=configuration['session_cookie_name'], GAFFER_NATIVE_APPLE_FIXTURE_MODE=configuration['fixture_mode'], GAFFER_NATIVE_APPLE_FIXTURE_SUBJECT=configuration['fixture_subject'], GAFFER_NATIVE_APPLE_FIXTURE_KID=configuration['fixture_kid'], GAFFER_NATIVE_APPLE_FIXTURE_PRIVATE_KEY_DER=key, GAFFER_WIRE_JOURNAL_DIRECTORY=journal, GAFFER_WIRE_MATCH_SELECTION=json.dumps(selection, separators=(',', ':')))
            if args.journey_fixture:
                if configuration.get('journey_fixture') != args.journey_fixture or configuration.get('opening_version') != 2:
                    raise RuntimeError('unexpected journey fixture configuration')
                environment['GAFFER_WIRE_JOURNEY_FIXTURE'] = args.journey_fixture
            if second_cycle:
                environment['GAFFER_WIRE_NEXT_FRIENDLY'] = '1'
            if third_cycle:
                environment['GAFFER_WIRE_THIRD_FRIENDLY'] = '1'
            if args.offer_review_fourth:
                environment['GAFFER_WIRE_OFFER_REVIEW_FOURTH'] = '1'
            probe = subprocess.Popen([str(app / 'apple/build-native-tests/apple-wire-probe')], env=environment, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, start_new_session=True)
            del key, environment
            output, _ = probe.communicate(timeout=240 if args.offer_review_fourth else 180 if args.third_friendly else 120 if args.journey_fixture else 60)
            result = json.loads(output)
            (evidence / 'native.json').write_text(json.dumps(result, indent=2) + '\n')
            if probe.returncode != 0 or result.get('result') != 'PASS':
                raise RuntimeError('native wire failed')
            clean_process_group(probe)
            probe = None
        stage = 'backend-effects'
        fixture.stdin.write(b'snapshot\n')
        fixture.stdin.flush()
        event = json.loads(read_line(fixture.stdout, 15))
        if event.get('event') != 'native-apple-fixture-snapshot':
            raise RuntimeError('snapshot unavailable')
        backend_report = json.loads(backend_evidence.read_text())
        state = backend_report['backend_effects']
        expected_version = result['offer_review_fourth']['saved_version'] if args.offer_review_fourth else (12 if args.third_friendly else 10 if second_cycle else 7 if args.journey_fixture else 3)
        if type(expected_version) is not int or expected_version < 1:
            raise RuntimeError('invalid native final version')
        if state['balance'] != 499 or state['grants'] != [{'amount': 500, 'balance_after': 500}] or len(state['careers']) != 1 or state['careers'][0]['version'] != expected_version:
            raise RuntimeError('unexpected backend effects')
        if hashes != {str(p.relative_to(app)): hashlib.sha256(p.read_bytes()).hexdigest() for p in paths}:
            raise RuntimeError('native source changed during execution')
        backend_source = backend_report['source']
        if second_cycle and (backend_source['revision'] != next_backend_revision or subprocess.check_output(['git', '-C', str(backend), 'rev-parse', 'HEAD'], text=True).strip() != next_backend_revision or subprocess.check_output(['git', '-C', str(backend), 'status', '--porcelain', '--untracked-files=no'], text=True)):
            raise RuntimeError('Backend revision or tracked source changed during execution')
        if any(hashlib.sha256((backend / 'web' / p).read_bytes()).hexdigest() != digest for p, digest in backend_source['sha256'].items()):
            raise RuntimeError('backend source changed during execution')
        if match_hashes != {p: hashlib.sha256((backend / 'web/backend' / p).read_bytes()).hexdigest() for p in match_paths}:
            raise RuntimeError('match runtime source changed during execution')
        if weekly_hashes != {p: hashlib.sha256((backend / 'web/backend' / p).read_bytes()).hexdigest() for p in weekly_paths}:
            raise RuntimeError('weekly runtime source changed during execution')
        if decision_hashes != {p: hashlib.sha256((backend / 'web/backend' / p).read_bytes()).hexdigest() for p in decision_paths}:
            raise RuntimeError('decision runtime source changed during execution')
        if third_cycle and third_artifacts != {str(path.relative_to(backend / 'web')):hashlib.sha256(path.read_bytes()).hexdigest() for path in artifact_paths}:
            raise RuntimeError('Third dependency/build artifacts changed during execution')
        if args.offer_review_fourth and (sorted(path for path in (backend / 'web/frontend/dist').rglob('*') if path.is_file()) != shell_files or any(path.resolve() != path for path in artifact_paths)):
            raise RuntimeError('Offer-review physical runtime or five-file shell inventory changed')
        if review_hashes != {p: hashlib.sha256((backend / 'web' / p).read_bytes()).hexdigest() for p in review_paths}:
            raise RuntimeError('offer-review runtime source changed during execution')
        provenance = {'native_revision': subprocess.check_output(['git', '-C', str(app), 'rev-parse', 'HEAD'], text=True).strip(), 'native_source_sha256': hashes, 'backend_source': backend_source, 'backend_match_source_sha256': match_hashes, 'backend_weekly_source_sha256': weekly_hashes, 'backend_decision_source_sha256': decision_hashes, 'journey_fixture': args.journey_fixture, 'next_friendly': second_cycle, 'third_friendly': args.third_friendly, 'backend_third_dependency_artifact_sha256': third_artifacts if third_cycle else {}, 'offer_review_fourth': args.offer_review_fourth, 'backend_offer_review_source_sha256': review_hashes, 'php_test_memory_limit': '512M' if args.offer_review_fourth else None}
        (evidence / 'source.json').write_text(json.dumps(provenance, indent=2) + '\n')
        stage = 'fixture-shutdown'
        fixture.stdin.write(b'stop\n')
        fixture.stdin.flush()
        if fixture.wait(timeout=10) != 0:
            raise RuntimeError('fixture shutdown failed')
        clean_process_group(fixture)
        fixture = None
        print(json.dumps({'result': 'PASS', 'native_checks': result['check_count'], 'backend_balance': 499, 'evidence_directory': str(evidence), 'limits': result['limits']}))
    except (Exception, KeyboardInterrupt):
        # Credentials/provider errors and arbitrary process output must never reach the log.
        print(json.dumps({'result': 'FAIL', 'stage': stage, 'code': 'controlled_wire_failed'}))
        return 1
    finally:
        for descriptor in (read_fd, write_fd):
            if descriptor is not None:
                os.close(descriptor)
        if fixture is not None:
            try:
                fixture.stdin.write(b'stop\n')
                fixture.stdin.flush()
                fixture.wait(timeout=10)
            except (OSError, subprocess.TimeoutExpired):
                pass
        for process in (probe, fixture, compiler):
            clean_process_group(process)
        signal.signal(signal.SIGTERM, previous_term)
    return 0


if __name__ == '__main__':
    sys.exit(main())
