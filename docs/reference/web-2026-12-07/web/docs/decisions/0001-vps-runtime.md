# ADR 0001 — VPS runtime and publication path

**Status:** Accepted with verification items  
**Date:** 2026-10-18  

## Context

The Gaffer Web will run on an existing Linux VPS for `thegafferfootballgame.co.uk`. PHP is installed and a MySQL database is installed and ready. The website document root is:

```text
/var/www/vhosts/thegafferfootballgame.co.uk/httpdocs/
```

The game will be published below the `game/` subfolder:

```text
/var/www/vhosts/thegafferfootballgame.co.uk/httpdocs/game/
```

Expected public URL:

```text
https://thegafferfootballgame.co.uk/game/
```

Public HTTP inspection on 2026-10-18 verified that the hostname resolves, Nginx serves the site over HTTPS, and HTTP redirects to the HTTPS `/game/` URL. `/game/` currently returns `404`, which is expected before the application is deployed.

## Decision

- Build the application for the `/game/` base path rather than `/`.
- Configure Vite's production base and the client router basename as `/game/`.
- Expose application APIs beneath `/game/api/v1/` unless verified VPS routing requires a documented alternative.
- Scope first-party session and CSRF cookies to the narrowest compatible path, normally `/game`.
- Expose only Laravel's public entry point and public assets through `/game/`.
- Keep `.env`, application source, logs, backups and private storage outside the public document tree wherever the hosting layout permits.
- Use the existing MySQL service with a dedicated database user and least-privilege grants.
- Verify PHP/MySQL versions and PHP extensions before choosing and locking the Laravel version.

## Preferred filesystem arrangement

If the VPS permits directories adjacent to `httpdocs`, use:

```text
/var/www/vhosts/thegafferfootballgame.co.uk/
  app/
    releases/<release-id>/
    current -> releases/<release-id>/
    shared/
      .env
      storage/
  httpdocs/
    game -> ../app/current/public
```

If the hosting control panel does not permit that layout, use its supported protected application-root mechanism. The invariant is that `/game/` exposes only public assets and `index.php`.

## Required verification

- [x] Ubuntu 24.04.5 LTS, Linux 6.8.0-107-generic, x86_64.
- [x] 2 CPU, 3.8 GiB RAM, no swap, 116 GiB disk with 94 GiB available at inspection time.
- [x] The domain is assigned to the enabled/running `plesk-php84-fpm` handler (PHP 8.4.26). PHP 8.3.35 FPM is also installed and enabled, but is not the selected production runtime.
- [x] Plesk PHP 8.4 provides PDO MySQL, mysqli/mysqlnd, mbstring, XML, curl, zip, zlib, intl, OpenSSL, Redis and OPcache required by the application.
- [x] Composer 2.10.3 is installed for the CLI runtime.
- [x] MariaDB server 10.11.14 is verified on the local UNIX socket. The empty application database `admin_thegafferweb` was converted to `utf8mb4`/`utf8mb4_unicode_ci`; `gaffweb` was restricted to local access, its privileges were reviewed and its password was rotated after a verifier appeared in diagnostic output. Following correction of an initial authentication mismatch, the PHP 8.4 integration test authenticated successfully and proved InnoDB row-lock contention using the application account. No credential or verifier is retained in this repository.
- [x] Global `sql_mode` omits strict mode, so the Laravel MariaDB connection explicitly enables it. The real-VPS PHP 8.4 integration proof verified `STRICT_TRANS_TABLES`, `ERROR_FOR_DIVISION_BY_ZERO` and `NO_ENGINE_SUBSTITUTION` in the effective application session.
- [x] Nginx 1.30.5 fronts Apache 2.4.58 under Plesk. Plesk confirms physical hosting with `/var/www/vhosts/thegafferfootballgame.co.uk/httpdocs` as the WWW root, PHP/FastCGI support enabled, a Let's Encrypt certificate and permanent HTTP-to-HTTPS redirect. Nginx proxies ordinary requests to Apache at `127.0.0.1:7081`; Apache sends PHP to the domain PHP-FPM Unix socket. Apache disables `FollowSymLinks` but permits `SymLinksIfOwnerMatch`; a same-owner `httpdocs/game -> ../app/current/public` release link returned HTTP/2 200 for both static HTML and a PHP 8.4 JSON health probe.
- [x] External release-directory symlinks are supported when the link and target use matching subscription ownership.
- [x] Public-boundary probes denied access to `.env`, `composer.json`, `artisan`, `vendor/autoload.php`, `storage/logs/laravel.log` and `.git/config` with HTTP 403/404 responses; only the release `public` directory is exposed through `/game/`.
- [~] UFW reports `inactive`. The owner explicitly deferred identification of the active host/provider/Plesk filtering layer and externally listening services to pre-production hardening. UFW must not be enabled blindly on the managed server.
- [x] systemd and cron are available; Supervisor was not found. `plesk-php84-fpm`, Nginx, Apache and MariaDB services are running.
- [x] Public TLS and HTTP-to-HTTPS redirect behaviour for `/game/`.
- [!] Plesk reports 0 B of local backup files. Backup schedule, retention, off-VPS copy and restore procedure remain unverified.
- [ ] SMTP/transactional email provider.
- [ ] Hosted payment provider.

No credentials, passwords, API keys or full connection strings belong in this record.

## Verified capacity assessment

The VPS is sufficient for the initial private/invitation deployment. Start with one small PHP-FPM pool and one queue worker, measure memory, and avoid adding Redis until evidence requires it. The lack of swap is not a launch blocker at this scale, but it reduces protection from a transient memory spike; process limits and monitoring are required.

The subscription system account currently has `/bin/false` shell access. Deployment must therefore run through authorised root/Plesk automation or a deliberately provisioned restricted deployment account. Plesk log rotation is enabled at 10 MiB, retaining ten compressed files.

The probe responses expose `X-Powered-By` values for PHP and Plesk. Remove or suppress unnecessary version/product disclosure during Phase 1 deployment hardening.

Composer dependency resolution and CI target PHP 8.4, matching production rather than the development machine's PHP 8.5. Database integration tests target MariaDB 10.11.

Use a dedicated application database with `utf8mb4` and an explicit collation. Prefer `utf8mb4_unicode_ci` for MariaDB 10.11 unless a later internationalization test selects another MariaDB-supported collation. Do not use the WordPress, Plesk, phpMyAdmin, Roundcube or system databases for application tables.

## Consequences

Frontend asset URLs, router links, API calls, authentication redirects, email links, password-reset links and checkout return URLs must all be tested beneath `/game/`. A build that works only at the domain root is not deployable.
