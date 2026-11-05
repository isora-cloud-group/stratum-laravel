# Changelog — Stratum-Laravel (Enterprise Laravel Workload)

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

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
