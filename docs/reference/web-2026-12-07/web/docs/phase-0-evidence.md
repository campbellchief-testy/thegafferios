# Phase 0 evidence

**Date:** 2026-10-18  
**Status:** Locally complete; VPS verification pending  

## Local runtime

- PHP CLI: 8.5.9 with PDO MySQL, mysqli, mbstring, OpenSSL, XML, curl, zip and zlib available.
- Composer used for bootstrap: 2.10.3 (temporary local executable; production install method remains to be verified).
- Laravel application: 13.37.0, locked by Composer.
- Node: 26.8.1.
- npm: 11.19.0.
- Vite client uses `/game/` as its production base.
- No local MySQL server/client or container runtime was available.
- The VPS filesystem is not mounted on the local development machine.

These are development-machine facts, not claims about the VPS.

## Public endpoint observation

On 2026-10-18, `http://thegafferfootballgame.co.uk/game/` redirected to `https://thegafferfootballgame.co.uk/game/`. The HTTPS response identified Nginx and returned `404`, as expected before the application is deployed. This verifies public DNS, TLS and redirection only; it does not reveal the VPS PHP/MySQL runtime.

## VPS inventory received

The 2026-10-18 operator report established:

- Ubuntu 24.04.5 LTS on Linux 6.8.0-107-generic, x86_64.
- 2 logical CPUs, 3.8 GiB RAM, no swap.
- 116 GiB root disk, 22 GiB used and 94 GiB available.
- PHP CLI 8.3.6 NTS with Zend OPcache.
- Composer 2.10.3.
- MariaDB client 10.11.14.
- Nginx 1.30.5 fronting Apache 2.4.58.
- systemd and cron available; Supervisor not found.
- `httpdocs` exists; `httpdocs/game` was subsequently created as the verified public release link.

Plesk domain inspection confirmed physical hosting at `/var/www/vhosts/thegafferfootballgame.co.uk/httpdocs`, Let's Encrypt TLS, a permanent HTTP-to-HTTPS redirect, PHP/FastCGI support, and size-based log rotation at 10 MiB with ten compressed files. A read-only Plesk database query confirmed the domain's handler is `plesk-php84-fpm`. The subscription system user has `/bin/false` shell access. Plesk reported 0 B of local backup files, so backup scheduling, retention and off-VPS recovery remain open.

Generated-vhost inspection confirmed that Nginx uses `httpdocs` as its root and proxies ordinary traffic to Apache at `127.0.0.1:7081`. Apache passes PHP to `/var/www/vhosts/system/thegafferfootballgame.co.uk/php-fpm.sock`. No `/game/`-specific override currently exists.

The governing Apache directory policy disables `FollowSymLinks` but allows `SymLinksIfOwnerMatch` via `AllowOverride`. The proposed release link must therefore use the subscription owner consistently and be verified over HTTPS. From `httpdocs`, the correct relative target for the publication link is `../app/current/public`.

The live publication probe created `httpdocs/game -> ../app/current/public` with matching subscription ownership. `https://thegafferfootballgame.co.uk/game/` returned HTTP/2 200 with the expected static HTML, and `/game/health.php` returned HTTP/2 200 with the expected JSON through PHP 8.4.26. `readlink -f` resolved only to `/var/www/vhosts/thegafferfootballgame.co.uk/app/releases/phase0-probe/public`. Response headers currently disclose PHP and Plesk and require Phase 1 hardening.

Public-boundary probes returned only HTTP 403/404 for `/game/.env`, `/game/composer.json`, `/game/artisan`, `/game/vendor/autoload.php`, `/game/storage/logs/laravel.log` and `/game/.git/config`. No application-private path returned HTTP 200.

`ufw status verbose` reported `Status: inactive`. This does not establish whether nftables, iptables, firewalld, a Plesk extension or an upstream provider firewall supplies filtering, so no firewall mutation was made. The owner explicitly deferred that inventory and hardening until later; it remains a pre-production requirement rather than a Phase 0 blocker.

Follow-up inspection verified Plesk PHP 8.4.26 FPM as the running application-capable handler. Its module set includes PDO MySQL, mysqli/mysqlnd, mbstring, XML, curl, zip, zlib, intl, OpenSSL, Redis and OPcache. Plesk PHP 8.3.35 is also installed, but PHP 8.4 is the selected deployment and CI target.

MariaDB server 10.11.14 is running locally over `/run/mysqld/mysqld.sock`. Nginx, Apache, cron and `plesk-php84-fpm` are running under systemd.

The database report confirms InnoDB, server `utf8mb4` and `utf8mb4_general_ci`. It does not show a dedicated application database. Existing databases belong to system/control-panel, WordPress, phpMyAdmin or Roundcube workloads and must not be reused. The server's current SQL mode is non-strict; the Laravel database connection or server policy must enable `STRICT_TRANS_TABLES` before application migrations run.

The scaffolded Laravel `mariadb` connection already specifies `utf8mb4`, `utf8mb4_unicode_ci` and `strict => true`. Deployment must select `DB_CONNECTION=mariadb` and verify the effective session mode after connecting with the production application user.

Plesk subsequently reported the dedicated database as `admin_thegafferweb`, initially configured with `utf8mb3` and `utf8mb3_general_ci`, with application username `gaffweb`. A direct account query found `gaffweb` at host `%`; `SHOW GRANTS` confirmed database-wide application and schema privileges, plus routine/event/trigger privileges that were not currently required. The database contained zero tables. The operator subsequently converted it to `utf8mb4`/`utf8mb4_unicode_ci`, restricted the account to local access, reviewed its privileges and rotated its password. After correcting an initial authentication mismatch, the PHP 8.4 integration suite authenticated as `gaffweb` and passed all three real-VPS proofs: InnoDB row-lock contention, stale optimistic-version rejection and Laravel-enforced strict SQL mode. No verifier or credential is retained in this repository.

## Deterministic fixture

Command:

```sh
python3 web/tools/generate_phase0_fixtures.py
python3 web/tools/generate_phase0_fixtures.py
shasum -a 256 web/fixtures/phase0/baseline.json
```

Both generations must print the same hash. The fixture covers world, player, calendar, finance, RNG, match and timeline state.

Verified local SHA-256:

```text
5abd3618c9d430cd7df3be351288ba71f2571d2e75a1025af79782b47629ec99
```

## Architecture proofs

### Laravel session and authentication

`web/backend/tests/Feature/PhaseZeroSessionTest.php` proves that Laravel session state survives requests and that the `auth` middleware rejects an unauthenticated request while accepting an authenticated session.

### Deterministic PHP match

`PhaseZeroMatchProof` consumes explicit seed and strengths. Its result is checked both for repeatability and against the canonical cross-language fixture.

### Snapshot integrity and recovery primitive

`SnapshotCodec` recursively canonicalizes JSON-compatible state, compresses it with gzip and records SHA-256 plus uncompressed length. Tests prove exact semantic round-trip and rejection of a corrupted payload. Multi-generation MySQL head switching remains Phase 3 work; Phase 0 proves the codec/integrity boundary.

### TypeScript timeline consumption

`web/frontend/src/phase0/timeline.test.ts` loads the shared authoritative fixture, produces playback frames without score calculation and rejects duplicate action identifiers.

### MySQL locking

`web/backend/tests/Integration/MySqlLockingProofTest.php` is ready to run against MySQL using:

```sh
PHASE0_MYSQL_DSN='mysql:host=HOST;dbname=DATABASE;charset=utf8mb4' \
PHASE0_MYSQL_USER='USER' \
PHASE0_MYSQL_PASSWORD='PASSWORD' \
php web/backend/vendor/bin/phpunit web/backend/tests/Integration/MySqlLockingProofTest.php
```

It is intentionally skipped without credentials. It creates and removes a dedicated `phase0_career_heads` proof table, so it should run against a disposable test database rather than the production application database. This proof and the VPS inventory prevent Phase 0 from being declared fully complete yet.

`.github/workflows/phase0.yml` provisions MySQL 8.4 as a disposable CI service and runs this proof alongside the PHP and TypeScript suites. It will provide the required independent MySQL evidence when the workflow runs after the branch is pushed.

## VPS inventory command

Run on the VPS without embedding credentials:

```sh
bash web/deploy/scripts/collect-vps-phase0.sh > phase0-vps-report.txt
```

Review the output for secrets before sharing it. Transfer the verified facts—not credentials—into ADR 0001.
