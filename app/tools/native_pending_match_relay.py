"""Private fixed-origin relay for the pending-match native test executable only."""
import copy
import hashlib
import http.client
from http.server import BaseHTTPRequestHandler, HTTPServer
import json
import re
import socket
import threading
from urllib.parse import urlsplit

MAX_BODY = 16384
MAX_REPLY = 8 * 1024 * 1024
UUID = re.compile(r'[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}\Z')


def object_json(data):
    def pairs(values):
        result = dict(values)
        if len(values) != len(result):
            raise ValueError('duplicate object field')
        return result
    return json.loads(data, object_pairs_hook=pairs, parse_constant=lambda _: (_ for _ in ()).throw(ValueError('nonfinite')))


def body_hash(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True, separators=(',', ':'), ensure_ascii=False).encode()).hexdigest()


def match_shape(value):
    def integer(item, minimum=0, maximum=9007199254740991):
        return type(item) is int and minimum <= item <= maximum
    def word(item):
        return type(item) is str and re.fullmatch(r'[A-Za-z0-9_-]{1,80}', item) is not None
    fields = {'positioning', 'possession', 'passing', 'aggression', 'defence', 'offside', 'marking'}
    if value['playback_mode'] not in ['full', 'key-actions', 'critical-only', 'instant'] or not word(value['formation']) or not word(value['mentality']):
        return False
    starting, bench = value['starting'], value['bench']
    if type(starting) is not list or type(bench) is not list or len(starting) != 11 or len(bench) > 5 or not all(integer(k) for k in starting + bench) or len(set(starting + bench)) != len(starting + bench):
        return False
    tactics, personal, plans = value['tactics'], value['individual_tactics'], value['planned_substitutions']
    if type(tactics) is not dict or set(tactics) != fields or not all(word(v) for v in tactics.values()) or type(personal) is not dict or len(personal) > 4096 or type(plans) is not list or len(plans) > 3:
        return False
    for key, overrides in personal.items():
        if type(key) is not str or not re.fullmatch(r'0|[1-9][0-9]{0,15}', key) or int(key) > 9007199254740991 or type(overrides) is not dict or not set(overrides) <= fields or not all(word(v) for v in overrides.values()):
            return False
    for plan in plans:
        required = {'outgoing_player_key', 'incoming_player_key', 'earliest_minute'}
        if type(plan) is not dict or not required <= set(plan) <= required | {'new_formation', 'new_slot_index'} or not integer(plan['outgoing_player_key']) or not integer(plan['incoming_player_key']) or not integer(plan['earliest_minute'], 1, 120) or ('new_slot_index' in plan and not integer(plan['new_slot_index'], 0, 10)) or ('new_formation' in plan and not word(plan['new_formation'])):
            return False
    return True


class Policy:
    def __init__(self, host):
        self.host = host
        self.career = None
        self.match_key = None
        self.load_key = None

    def bind(self, career):
        if type(career) is not int or not 1 <= career <= 9007199254740991 or self.career not in [None, career]:
            raise ValueError('invalid owned binding')
        self.career = career

    def arm(self, key):
        if type(key) is not str or not UUID.fullmatch(key) or self.match_key is not None:
            raise ValueError('invalid match binding')
        self.match_key = key

    def classify(self, method, path, headers, data):
        allowed = {'host', 'accept', 'accept-encoding', 'accept-language', 'content-type', 'content-length', 'cookie', 'user-agent', 'connection', 'cache-control', 'pragma', 'x-xsrf-token', 'x-request-id'}
        if method not in ['GET', 'POST'] or not path.startswith('/') or len(path) > 256 or any(x in path for x in ['%', '?', '#', '\\', '..', '//']):
            raise ValueError('request denied')
        if headers.get_all('Host', []) != [self.host] or len(headers.get_all('Content-Length', [])) > 1:
            raise ValueError('framing denied')
        if len({k.lower() for k, _ in headers.items()}) != len(list(headers.items())) or len(headers.get('Cookie', '')) > 16384 or sum(len(k) + len(v) for k, v in headers.items()) > 32768 or any(k.lower() not in allowed or any(c in v for c in ['\r', '\n', '\0']) for k, v in headers.items()):
            raise ValueError('headers denied')
        length = headers.get('Content-Length', '0')
        if not length.isascii() or not length.isdecimal() or int(length) != len(data) or len(data) > MAX_BODY or headers.get('Connection', '').lower() not in ['', 'close', 'keep-alive']:
            raise ValueError('body denied')
        if method == 'GET':
            if data:
                raise ValueError('GET body denied')
            routes = {'/': 'bootstrap', '/api/v1/auth/me': 'identity', '/api/v1/careers': 'library', '/api/v1/me/credits': 'credits'}
            if self.career:
                root = f'/api/v1/careers/{self.career}'
                routes[root] = 'career'
                routes.update({root + suffix: 'projection' for suffix in ['/football/club', '/football/squad', '/football/divisions', '/football/fixtures', '/football/calendar', '/economy', '/living-career']})
                if self.load_key:
                    routes[root + '/loads/' + self.load_key] = 'load-receipt'
                if self.match_key:
                    routes[root + '/matches/' + self.match_key] = 'match-receipt'
                    routes[root + '/matches/' + self.match_key + '/summary'] = 'match-summary'
            if path not in routes:
                raise ValueError('route denied')
            return routes[path], None
        if headers.get('Content-Type', '').split(';')[0].strip().lower() != 'application/json':
            raise ValueError('content type denied')
        value = object_json(data)
        if type(value) is not dict:
            raise ValueError('object required')
        if path == '/api/v1/auth/apple/challenges' and value == {'client_id': 'uk.co.thegafferfootballgame.preview'}:
            return 'apple-challenge', value
        if path == '/api/v1/auth/apple/exchange' and set(value) == {'challenge_id', 'state', 'identity_token', 'authorization_code'} and all(type(v) is str for v in value.values()) and re.fullmatch(r'[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}', value['challenge_id']) and re.fullmatch(r'[A-Za-z0-9_-]{43}', value['state']) and 1 <= len(value['authorization_code'].encode()) <= 1024 and value['identity_token'] == value['authorization_code']:
            return 'apple-exchange', value
        if path == '/api/v1/auth/logout' and value == {}:
            return 'logout', value
        if path == '/api/v1/auth/login' and set(value) == {'email', 'password'} and value['email'] == 'alpha@session-probe.example.test' and type(value['password']) is str and 1 <= len(value['password'].encode()) <= 1024:
            return 'outsider-login', value
        if self.career:
            root = f'/api/v1/careers/{self.career}'
            if path == root + '/loads' and set(value) == {'idempotency_key'} and type(value['idempotency_key']) is str and UUID.fullmatch(value['idempotency_key']):
                if self.load_key not in [None, value['idempotency_key']]:
                    raise ValueError('replacement load denied')
                self.load_key = value['idempotency_key']
                return 'load', value
            if path == root + '/matches' and self.match_key and set(value) == {'operation_id', 'expected_version', 'fixture_index', 'playback_mode', 'formation', 'starting', 'bench', 'tactics', 'individual_tactics', 'planned_substitutions', 'mentality'} and value['operation_id'] == self.match_key and type(value['expected_version']) is int and value['expected_version'] == 2 and type(value['fixture_index']) is int and value['fixture_index'] == -4 and match_shape(value):
                return 'match', value
        raise ValueError('mutation denied')


class PendingMatchRelay:
    def __init__(self, upstream_base, port, fault):
        parsed = urlsplit(upstream_base)
        if parsed.scheme != 'http' or parsed.hostname != '127.0.0.1' or not parsed.port or parsed.path not in ['', '/'] or parsed.username or parsed.password or parsed.query or parsed.fragment or parsed.port in [18801, 18817] or port in [18801, 18817] or fault not in ['before-forward', 'after-commit']:
            raise ValueError('fixed isolated origin required')
        self.lock = threading.RLock()
        self.calls = []
        self.receipt_fault = None
        self.fault = fault
        self.counts = {'match_attempts': 0, 'match_forwards': 0, 'match_drops': 0, 'load_attempts': 0, 'load_forwards': 0, 'unexpected_resends': 0, 'withheld_bytes': 0}
        owner = self

        class Handler(BaseHTTPRequestHandler):
            protocol_version = 'HTTP/1.1'
            def log_message(self, *_):
                pass
            def setup(self):
                super().setup()
                self.connection.settimeout(120)
            def send_body(self, status, data, headers=()):
                self.send_response(status)
                for key, value in headers:
                    if key.lower() in ['content-type', 'cache-control', 'x-request-id', 'set-cookie']:
                        self.send_header(key, value)
                self.send_header('Content-Length', str(len(data)))
                self.send_header('Connection', 'close')
                self.end_headers()
                self.wfile.write(data)
                self.close_connection = True
            def drop(self):
                self.close_connection = True
                try:
                    self.connection.shutdown(socket.SHUT_RDWR)
                except OSError:
                    pass
                self.connection.close()
            def deny(self):
                with owner.lock:
                    owner.calls.append({'sequence': len(owner.calls) + 1, 'label': 'denied'})
                self.send_body(403, b'{"error":"test_relay_denied"}')
            def do_GET(self):
                self.proxy()
            def do_POST(self):
                self.proxy()
            def do_PUT(self):
                self.deny()
            do_PATCH = do_DELETE = do_HEAD = do_TRACE = do_OPTIONS = do_CONNECT = do_PUT
            def proxy(self):
                try:
                    length = self.headers.get('Content-Length', '0')
                    if not length.isascii() or not length.isdecimal() or int(length) > MAX_BODY or len(self.headers.get_all('Content-Length', [])) > 1:
                        raise ValueError('length denied')
                    data = self.rfile.read(int(length))
                    with owner.lock:
                        label, value = owner.policy.classify(self.command, self.path, self.headers, data)
                        if len(owner.calls) >= 1000:
                            raise ValueError('call limit')
                        call = {'sequence': len(owner.calls) + 1, 'label': label, 'forwarded': False, 'status': None, 'drop': None}
                        owner.calls.append(call)
                        if label in ['match', 'load']:
                            counter = label + '_attempts';owner.counts[counter] += 1
                            call['body_sha256'] = body_hash(value)
                            if owner.counts[counter] > 1:
                                owner.counts['unexpected_resends'] += 1;call['drop'] = 'unexpected-resend';self.drop();return
                        if label == 'match' and owner.fault == 'before-forward':
                            owner.counts['match_drops'] += 1;call['drop'] = owner.fault;self.drop();return
                        if label == 'match-receipt' and owner.receipt_fault:
                            mode = owner.receipt_fault;owner.receipt_fault = None
                            call['injected'] = mode;call['status'] = 503 if mode == '503' else 200
                            self.send_body(503 if mode == '503' else 200, b'{"error":{"code":"receipt_unavailable","message":"Unavailable"}}' if mode == '503' else b'{"data":', [('Content-Type', 'application/json')]);return
                except (ValueError, UnicodeError, OSError, RecursionError):
                    self.deny();return
                connection = http.client.HTTPConnection('127.0.0.1', parsed.port, timeout=120)
                try:
                    headers = {key: self.headers[key] for key in ['Accept', 'Content-Type', 'Cookie', 'X-XSRF-TOKEN', 'X-Request-ID', 'User-Agent'] if key in self.headers}
                    with owner.lock:
                        call['forwarded'] = True
                        if label in ['match', 'load']:
                            owner.counts[label + '_forwards'] += 1
                    connection.request(self.command, self.path, body=data if self.command == 'POST' else None, headers=headers)
                    response = connection.getresponse()
                    budget = 65536 if label == 'match-receipt' else 524288 if label == 'match-summary' else MAX_REPLY
                    reply = response.read(budget + 1)
                    if 300 <= response.status < 400 or len(reply) > budget or response.getheader('Transfer-Encoding') or response.getheader('Content-Encoding', 'identity') != 'identity':
                        raise ValueError('upstream response denied')
                    with owner.lock:
                        call['status'] = response.status
                    if label == 'match':
                        decoded = object_json(reply)
                        if response.status != 200 or type(decoded) is not dict or type(decoded.get('data')) is not dict or type(decoded['data'].get('match')) is not dict:
                            raise ValueError('positive match response required')
                        with owner.lock:
                            call['drop'] = owner.fault;owner.counts['match_drops'] += 1;owner.counts['withheld_bytes'] += len(reply)
                        self.drop()
                    else:
                        self.send_body(response.status, reply, response.getheaders())
                except (OSError, ValueError, RecursionError, http.client.HTTPException):
                    with owner.lock:
                        call['relay_error'] = True
                    self.drop()
                finally:
                    connection.close()

        self.server = HTTPServer(('127.0.0.1', port), Handler)
        self.base = f'http://127.0.0.1:{self.server.server_port}/'
        self.policy = Policy(f'127.0.0.1:{self.server.server_port}')
        self.thread = threading.Thread(target=self.server.serve_forever, kwargs={'poll_interval': .1}, daemon=True)
        self.thread.start()

    def inject_receipt(self, mode):
        with self.lock:
            if mode not in ['503', 'malformed'] or self.receipt_fault is not None:
                raise ValueError('invalid private fault')
            self.receipt_fault = mode

    def snapshot(self):
        with self.lock:
            return copy.deepcopy({'counts': self.counts, 'calls': self.calls})

    def close(self):
        self.server.shutdown();self.server.server_close();self.thread.join(timeout=3)
        if self.thread.is_alive():
            raise RuntimeError('relay did not stop')
