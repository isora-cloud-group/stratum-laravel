# Changelog — Stratum-Laravel (Enterprise Laravel Workload)

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [3.1.0] - 2026-11-22

### Added
- **Three Exclusive Modes & Mode-Scoped Workers (`ADR-0006`):** Refactored `docker-compose.yml` to `delegated` (`app-delegated`, `delegated-worker`), `isolated` (`app-isolated`, `isolated-worker`, dedicated `postgres` + `valkey`), and `test` (`app-test` loopback `127.0.0.1:${APP_LOCAL_PORT:-8000}:80`, `test-worker`). Shared dedicated services (`worker-dedicated`, `postgres`, `valkey`) use non-conflicting labels so `stratum doctor` accurately classifies active modes.
- **Explicit Outbound Profiles & Prefix-Scoped Valkey 8.1 ACLs:** `docker-compose.outbound.yml` attaches `app-delegated` / `app-isolated` with explicit `profiles:`; `public/index.php` authenticates with `CACHE_USER` (`$client->auth([$user, $pass])`) and configures `Redis::OPT_PREFIX` (`CACHE_PREFIX`). Dedicated `valkey` enforces `user default off`, `user healthcheck -@all +ping` (`VALKEY_HEALTHCHECK_PASSWORD`), and prefix-scoped app ACL rules.
- **1:1 Env Contract & Runtime Hardening Assertion:** Aligned `.env.example` 1:1 with Compose (`APP_TEST_NETWORK`, `CACHE_USER`, `CACHE_PREFIX`, `VALKEY_HEALTHCHECK_PASSWORD`), added `AUDITORIA*.md` to `.gitignore`, and extended `.github/workflows/ci.yml` to assert `disable_functions` (`B4`) and Valkey prefix ACL isolation at runtime under `--profile test`.

### Fixed
- **`s6-overlay` PID 1 Conflict (`init: true`):** Removed `init: true` from `x-app-common` and `x-worker-common` (`serversideup/php:8.4-fpm-nginx-alpine` runs `s6-overlay` `/init` as its own PID 1 supervisor; wrapping it in `tini` failed with `s6-overlay-suexec: fatal: can only run as pid 1`), while preserving `init: true` on `postgres` and `valkey`.

### Removed
- Retired legacy profiles (`multi-org*`, `unique-org*`, `standalone`, `all`), `stratum_applications`, and `STRATUM_APPLICATIONS_NETWORK`.

---

## [3.0.0] - 2026-11-22

### Added
- **Five-Scenario Explicit Compose Profiles (`ADR-0006`):** Added dedicated services `app-multi-org`, `app-multi-org-dedicated`, `app-unique-org`, `app-unique-org-dedicated`, and `app-standalone`, along with scenario-scoped workers (`multi-org-worker`, `unique-org-worker`, `worker-dedicated` for `multi-org-dedicated-worker` / `unique-org-dedicated-worker` / `standalone-worker`). Zero unprofiled services remain; legacy `all` profile removed.
- **Private Dedicated Engine Network (`app_internal`):** Provisioned `${APP_INTERNAL_NETWORK:-stratum_${APP_PROJECT:-laravel}_internal}` (`internal: true`, `enable_ipv6: false`) confining `postgres` (`scram-sha-256`) and `valkey` (`valkey/valkey:8.1-alpine`) strictly away from `stratum_applications`, `tenant_network`, and `stratum_dmz`.
- **Optional Web-Only Outbound Override (`docker-compose.outbound.yml`):** Allows authorized web services to join `stratum_outbound` without exposing persistence engines or workers.
- **Third-Party License Governance & Supply Chain Tooling:** Added [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md), `renovate.json`, and updated `.gitattributes`.
- **Expanded CI Matrix (`.github/workflows/ci.yml`):** Added `actionlint`, `hadolint` (`hadolint/hadolint:v2.12.0-alpine`), `gitleaks`, `trivy` (`aquasec/trivy:0.58.2`), 5-profile validation matrix, unprofiled/`:latest`/`0.0.0.0` invariant checks, and live `standalone` smoke tests covering `read_only: true`, `/health`, Valkey ACLs, and `ENABLE_SECURITY_HARDENING=true`.

### Changed
- **Uniform Tier 3 Environment Contract:** Standardized `.env.example` around `APP_PROJECT`, `TENANT_ORG`, `APP_PORT`, `APP_LOCAL_PORT`, `DB_NAME`, `DB_USER`, `CACHE_HOST`, `CACHE_PORT`, `CACHE_PASSWORD`, and pinned image variables while bridging Laravel's `DB_DATABASE`/`DB_USERNAME`/`REDIS_*` aliases inside Compose and `public/index.php`.
- **Valkey 8.1 ACL Migration (`ADR-0005`):** Replaced `redis:7-alpine` with `valkey/valkey:8.1-alpine` (BSD-3-Clause), `user: "999:1000"`, `/tmp/users.acl` (`0600`) loaded via `--aclfile` disabling `ACL`, `CONFIG`, `MODULE`, `DEBUG`, `SHUTDOWN`, `SAVE`, `BGSAVE`, `BGREWRITEAOF`, `REPLICAOF`, and `SLAVEOF`, `allkeys-lru`, decoupled `--maxmemory` (`192mb` inside `256m` cgroup limit), and `REDISCLI_AUTH` healthcheck.
- **Dockerfile Pinning & Build Pre-Rendering:** Pinned `COMPOSER_VERSION=2.8`, `NODE_VERSION=22-alpine`, `PHP_VERSION=8.4`, `LARAVEL_IMAGE_TAG=3.0.0`, `POSTGRES_VERSION=16-alpine`, `STRATUM_CACHE_VERSION=8.1-alpine`. Pre-rendered IPv4 Nginx configs at build time and set `DISABLE_DEFAULT_CONFIG=true` so `serversideup/php:8.4-fpm-nginx-alpine` boots cleanly under `read_only: true`.
- **Zero Public Ports Terminology (`ADR-0007`):** Updated `README.md`, `docs/MANUAL_DE_USO.md`, `SECURITY.md`, `CLAUDE.md`, and `.cursorrules` for Zero Public Ports (`127.0.0.1` loopback exception strictly on `app-standalone`), Linux kernel network namespaces + `DOCKER-USER`, Valkey queue-drain migration notice, nominative Redis® trademark notice, and Shared Responsibility scope.

### Fixed
- **`ENABLE_SECURITY_HARDENING=true` Under `www-data` & `read_only: true`:** Updated `scripts/harden-security.sh` and `Dockerfile` (`PHP_INI_SCAN_DIR="/usr/local/etc/php/conf.d:/tmp/stratum-php.d"`) to write `99-stratum-security.ini` into writable `/tmp/stratum-php.d` instead of root-owned `/etc/php84/conf.d`.
- **Read-Only Rootfs, Capabilities & Shared Storage:** Enabled `read_only: true` across all services (`app-*`, `worker-*`, `postgres`, `valkey`) with bounded `tmpfs` mounts (`/tmp`, `/run`, `/var/cache/nginx`, `/var/log/nginx`, `/var/www/html/bootstrap/cache`), removed unnecessary `cap_add` on `www-data`, added persistent shared `laravel_storage` volume, and added `HEALTHCHECK` to `Dockerfile` and `x-worker-common`.
- **Health Probe Accuracy & Metadata Exposure (`public/index.php`):** Added `DB_NAME`/`DB_USER`/`CACHE_*` support, Valkey health reporting, HTTP `503` (`DEGRADED`) when a configured critical component is `UNREACHABLE`, and removed `php_version` from the `/` discovery endpoint.
- **`.dockerignore` & `.env.example` Hardening:** Excluded `Dockerfile`, `docker-compose*.yml`, `renovate.json`, and `scripts/*` (except `scripts/harden-security.sh` consumed during build and cleaned afterward) from the webroot, and replaced the all-zero `APP_KEY` sample with a non-functional placeholder.

---

## [2.2.0] - 2026-11-05

### Added
- **Dual Operational Modes:** Added local standalone PostgreSQL 16 (`postgres:16-alpine`) and local Redis 7 (`redis:7-alpine`) services under `--profile standalone` and `--profile all`.
- **Decoupled Queue Worker:** Added dedicated asynchronous queue worker service (`worker`) under `--profile worker` and `--profile all`.
- **In-Memory Scratch Space:** Mounted volatile `/tmp` on `tmpfs` with configurable quota (`LARAVEL_TMPFS_SIZE`).
- **Cold-Start Probe & Entrypoint:** Built resilient `public/index.php` providing immediate fallback diagnostics for `/up`, `/health`, `/ready`, and `/` without requiring pre-installed vendor libraries.
- **Enterprise CI/CD Verification:** Added 4-stage GitHub Actions pipeline (`validate-compose`, `php-tests`, `docker-smoke-test`, `security-audit`).
- **Composer Package Manifest:** Added project metadata and PHP requirements in `composer.json`.
- **Security Script Permissions:** Formally registered executable bit (`100755`) for `scripts/harden-security.sh`.

### Changed
- **Timezone Standardization:** Migrated default timezone from `America/Bogota` to international `UTC` standard.
- **Documentation Overhaul:** Fully translated and modernized `docs/MANUAL_DE_USO.md` and `README.md` to 100% technical English.
- **Repository Metadata:** Updated upstream git remotes and documentation links to `isora-cloud-group`.

### Security
- Stripped all capabilities (`cap_drop: [ALL]`) across all containers.
- Enforced `no-new-privileges: true` and non-root execution (`USER www-data`).
- Verified Zero Host Ports invariant across all production configurations.

---

## [2.1.0] - 2026-10-24

### Added
- Enterprise-hardened PHP 8.4 / Laravel 11/12 runtime configuration.
- Split-horizon persistence integration via Stratum Layer 4 TCP Stream proxy.
- Dedicated sovereign Redis instance for session state, queue workers, and cache.
- Apache-2.0 licensing.

### Security
- Unprivileged UID `1000` execution across PHP-FPM and Nginx.
- Linux capability dropping (`cap_drop: ALL`) and privilege escalation prevention (`no-new-privileges: true`).
- Enforced zero host port publishing (`0.0.0.0` / `127.0.0.1`).
