"""Focused test-only relay checks; toy upstream is not a backend/engine proof."""
from email.message import Message
import http.client
from http.server import BaseHTTPRequestHandler, HTTPServer
import json
import threading
import unittest

from native_pending_match_relay import Policy, PendingMatchRelay, MAX_BODY

KEY = '01234567-89ab-4cde-8fab-0123456789ab'
MATCH = {'operation_id': KEY, 'expected_version': 2, 'fixture_index': -4, 'playback_mode': 'full', 'formation': '4-4-2-standard', 'starting': list(range(11)), 'bench': [11], 'tactics': dict(zip(['positioning', 'possession', 'passing', 'aggression', 'defence', 'offside', 'marking'], ['stay-back', 'keep-ball', 'short-passes', 'avoid-injury', 'half-pitch', 'play-safe', 'zonal'])), 'individual_tactics': {}, 'planned_substitutions': [], 'mentality': 'balanced'}


def encoded(value):
    return json.dumps(value, separators=(',', ':')).encode()


def headers(host='127.0.0.1:12345', body=b''):
    value = Message();value['Host'] = host
    if body:
        value['Content-Type'] = 'application/json';value['Content-Length'] = str(len(body))
    return value


class PolicyTests(unittest.TestCase):
    def setUp(self):
        self.policy = Policy('127.0.0.1:12345');self.policy.bind(1);self.policy.arm(KEY)

    def test_only_exact_routes_and_native_match(self):
        for path in ['/', '/api/v1/auth/me', '/api/v1/careers', '/api/v1/me/credits', '/api/v1/careers/1', '/api/v1/careers/1/football/squad', '/api/v1/careers/1/matches/' + KEY, '/api/v1/careers/1/matches/' + KEY + '/summary']:
            with self.subTest(path=path):
                self.policy.classify('GET', path, headers(), b'')
        body = encoded(MATCH)
        self.assertEqual(self.policy.classify('POST', '/api/v1/careers/1/matches', headers(body=body), body)[0], 'match')

    def test_denies_path_method_host_and_header_smuggling(self):
        for path in ['/api/v1/careers/2', '/api/v1/careers/1/weekly-accounts', '/api/v1/careers/1/matches/' + KEY.lower(), '/api/v1/careers/1?x=1', '/api/v1/careers/1#x', '/api/v1/%63areers/1', '//api/v1/careers', '/a/../api/v1/careers', 'http://127.0.0.1:12345/', '/api\\v1/careers']:
            # KEY is already lower case: use a different exact-case UUID below.
            if path == '/api/v1/careers/1/matches/' + KEY:
                continue
            with self.subTest(path=path), self.assertRaises(ValueError):
                self.policy.classify('GET', path, headers(), b'')
        for method in ['PUT', 'PATCH', 'HEAD', 'DELETE', 'OPTIONS', 'TRACE', 'CONNECT']:
            with self.assertRaises(ValueError):
                self.policy.classify(method, '/', headers(), b'')
        for bad in ['Host', 'Content-Length', 'Cookie', 'Authorization', 'Transfer-Encoding', 'Content-Encoding']:
            value = headers();value[bad] = 'synthetic-canary'
            if bad == 'Cookie':
                value[bad] = 'second-value'
            with self.subTest(header=bad), self.assertRaises(ValueError):
                self.policy.classify('GET', '/', value, b'')
        with self.assertRaises(ValueError):
            self.policy.classify('GET', '/', headers(host='evil.example'), b'')
        with self.assertRaises(ValueError):
            self.policy.classify('GET', '/api/v1/careers/1/matches/' + KEY.upper(), headers(), b'')

    def test_denies_mutations_duplicates_and_shape_changes(self):
        for body in [b'[]', b'{"client_id":1,"client\\u005fid":2}', b'{"x":NaN}', b'not-json', b'[' * 2000 + b']' * 2000, b' ' * (MAX_BODY + 1)]:
            with self.subTest(size=len(body)), self.assertRaises((ValueError, RecursionError)):
                self.policy.classify('POST', '/api/v1/auth/apple/challenges', headers(body=body), body)
        for field, value in [('operation_id', KEY.upper()), ('fixture_index', -3), ('fixture_index', -4.0), ('expected_version', True), ('expected_version', 2.0), ('starting', [0]), ('bench', [0]), ('tactics', []), ('individual_tactics', []), ('planned_substitutions', [{'outgoing_player_key': 1}]), ('unexpected', 'x')]:
            body = encoded({**MATCH, field: value})
            with self.subTest(field=field), self.assertRaises(ValueError):
                self.policy.classify('POST', '/api/v1/careers/1/matches', headers(body=body), body)
        body = encoded({'idempotency_key': KEY})
        self.assertEqual(self.policy.classify('POST', '/api/v1/careers/1/loads', headers(body=body), body)[0], 'load')
        body = encoded({'idempotency_key': KEY.upper()})
        with self.assertRaises(ValueError):
            self.policy.classify('POST', '/api/v1/careers/1/loads', headers(body=body), body)


class WireTests(unittest.TestCase):
    def setUp(self):
        self.upstream_calls = [];self.mode = 'normal';owner = self
        class Handler(BaseHTTPRequestHandler):
            def log_message(self, *_):
                pass
            def do_GET(self):
                self.reply()
            def do_POST(self):
                self.reply()
            def reply(self):
                owner.upstream_calls.append((self.command, self.path))
                self.rfile.read(int(self.headers.get('Content-Length', '0')))
                self.send_response(302 if owner.mode == 'redirect' else 200)
                self.send_header('Content-Type', 'application/json')
                self.send_header('Set-Cookie', 'session=synthetic-secret-canary; Path=/; HttpOnly')
                self.send_header('Set-Cookie', 'XSRF-TOKEN=synthetic-secret-canary; Path=/')
                if owner.mode == 'encoding':
                    self.send_header('Content-Encoding', 'gzip')
                if owner.mode == 'redirect':
                    self.send_header('Location', 'http://evil.invalid/')
                body = b' ' * 65537 if owner.mode == 'large' else encoded({'data': {'match': {'fixture_index': -4}}})
                self.send_header('Content-Length', str(len(body)));self.end_headers();self.wfile.write(body)
        self.server = HTTPServer(('127.0.0.1', 0), Handler)
        self.thread = threading.Thread(target=self.server.serve_forever, kwargs={'poll_interval': .05}, daemon=True);self.thread.start()
        self.relays = []

    def tearDown(self):
        for relay in self.relays:
            relay.close()
        self.server.shutdown();self.server.server_close();self.thread.join(timeout=2)

    def relay(self, fault):
        value = PendingMatchRelay(f'http://127.0.0.1:{self.server.server_port}/', 0, fault)
        value.policy.bind(1);value.policy.arm(KEY);self.relays.append(value);return value

    def call(self, relay, method, path, body=None):
        from urllib.parse import urlsplit
        connection = http.client.HTTPConnection('127.0.0.1', urlsplit(relay.base).port, timeout=3)
        try:
            connection.request(method, path, body=encoded(body) if body is not None else None, headers={'Content-Type': 'application/json', 'Cookie': 'synthetic-secret-canary', 'X-XSRF-TOKEN': 'synthetic-secret-canary'})
            response = connection.getresponse();return response.status, response.getheaders(), response.read()
        finally:
            connection.close()

    def test_cookie_headers_private_and_not_in_evidence(self):
        relay = self.relay('after-commit')
        status, fields, _ = self.call(relay, 'GET', '/')
        self.assertEqual(status, 200);self.assertEqual(len([v for k, v in fields if k.lower() == 'set-cookie']), 2)
        self.assertNotIn('synthetic-secret-canary', json.dumps(relay.snapshot()))

    def test_before_forward_is_headerless_and_counts_real_resends(self):
        relay = self.relay('before-forward')
        for _ in range(2):
            with self.assertRaises(http.client.RemoteDisconnected):
                self.call(relay, 'POST', '/api/v1/careers/1/matches', MATCH)
        self.assertEqual(self.upstream_calls, [])
        counts = relay.snapshot()['counts'];self.assertEqual(counts['match_attempts'], 2);self.assertEqual(counts['match_forwards'], 0);self.assertEqual(counts['unexpected_resends'], 1)

    def test_after_commit_forwards_once_and_private_receipt_faults(self):
        relay = self.relay('after-commit')
        with self.assertRaises(http.client.RemoteDisconnected):
            self.call(relay, 'POST', '/api/v1/careers/1/matches', MATCH)
        self.assertEqual(len(self.upstream_calls), 1)
        counts = relay.snapshot()['counts'];self.assertEqual(counts['match_attempts'], 1);self.assertEqual(counts['match_forwards'], 1);self.assertGreater(counts['withheld_bytes'], 0)
        for mode, expected in [('503', 503), ('malformed', 200)]:
            relay.inject_receipt(mode);status, _, _ = self.call(relay, 'GET', '/api/v1/careers/1/matches/' + KEY)
            self.assertEqual(status, expected)
        self.assertEqual(len(self.upstream_calls), 1)

    def test_redirect_encoding_and_receipt_overflow_do_not_pass(self):
        relay = self.relay('after-commit')
        for mode in ['redirect', 'encoding', 'large']:
            self.mode = mode
            with self.subTest(mode=mode), self.assertRaises(http.client.RemoteDisconnected):
                self.call(relay, 'GET', '/api/v1/careers/1/matches/' + KEY)
        self.assertEqual(sum(bool(call.get('relay_error')) for call in relay.snapshot()['calls']), 3)


if __name__ == '__main__':
    unittest.main()
