# Security Policy — Stratum-Laravel

**Repository:** `stratum-laravel`  
**Architect & Maintainer:** Sandra Gabriela Puerto Torres (SGPT) / Isora Cloud Group  
**Security Operations:** security@isora.com.co  
**General Contact:** contact@isora.com.co  
**Revision:** 3.1.0  
**Status:** Production  

---

## 1. Supported Versions

This workload template tracks the active security lifecycle of PHP, Laravel, and Stratum v3.1:

| Software / Baseline | Supported Versions | Status |
|---|---|---|
| PHP | 8.4 (pinned `serversideup/php:8.4-fpm-nginx-alpine`) | :white_check_mark: Active |
| Laravel | 11.x, 12.x | :white_check_mark: Active |
| Valkey (Delegated & Isolated/Test) | 8.1 (`valkey/valkey:8.1-alpine`, BSD-3-Clause) | :white_check_mark: Active |
| PostgreSQL (Isolated/Test) | 16 (`postgres:16-alpine`, `scram-sha-256`) | :white_check_mark: Active |
| Stratum Baseline | 3.1.x | :white_check_mark: Supported |
| Older Releases | < 3.1 | :x: Unsupported |

---

## 2. Security Hardening Measures

- **Zero Public Ports:** Production containers (`delegated`, `isolated`) never publish host ports on `0.0.0.0`, `::`, or public host NICs. Only `--profile test` publishes `127.0.0.1:${APP_LOCAL_PORT:-8000}:80` strictly on loopback (`ADR-0007`).
- **Three Exclusive Modes:** Every service in `docker-compose.yml` requires an explicit `profiles:` flag (`delegated`, `isolated`, `test`, plus `delegated-worker`, `isolated-worker`, `test-worker`). Legacy profiles (`multi-org*`, `unique-org*`, `standalone`, `all`) are removed (`ADR-0006`).
- **Linux Kernel Network Namespace Isolation:**
  - `delegated` connects solely to `stratum_${TENANT_ORG}_internal`.
  - `isolated` connects `app-isolated` to `stratum_${TENANT_ORG}_internal` + private `app_internal` (`internal: true`, `enable_ipv6: false`), while dedicated `postgres`, `valkey`, and `worker-dedicated` attach **exclusively** inside `app_internal`.
  - Workloads never attach directly to `stratum_dmz`, `stratum_tunnel`, `stratum_database_internal`, or `stratum_<org>_ingress` bays.
  - Optional internet egress (`docker-compose.outbound.yml`) is disabled by default and attaches web containers (`delegated` or `isolated`) only to `stratum_outbound` (`enable_icc=false`, `DOCKER-USER` filtered).
- **Read-Only Root Filesystem & Tmpfs:** All web, worker, PostgreSQL, and Valkey containers enforce `read_only: true` with bounded `tmpfs` mounts (`nosuid,nodev,noexec` on `/tmp`, `/var/cache/nginx`, `/var/log/nginx`, `/var/www/html/bootstrap/cache`, `/data`, `/var/run/postgresql`; `exec` strictly on `/run` required by `s6-overlay`) and persistent named volume `laravel_storage` for `/var/www/html/storage`.
- **Rootless & Capability Stripping:** Web and worker containers run as unprivileged `www-data` (`UID 82`) with `cap_drop: [ALL]` and `security_opt: [no-new-privileges:true]`.
- **Valkey 8.1 Least-Privilege ACLs:** Executes as `user: "999:1000"` (`valkey`) with `/tmp/users.acl` (`chmod 600`), `user default off`, isolated `user healthcheck -@all +ping` (`VALKEY_HEALTHCHECK_PASSWORD != CACHE_PASSWORD`), and app ACL (`<CACHE_USER>`) scoped to `~${CACHE_PREFIX}* &${CACHE_PREFIX}*` disabling `ACL`, `CONFIG`, `MODULE`, `DEBUG`, `SHUTDOWN`, `SAVE`, `BGSAVE`, `BGREWRITEAOF`, `REPLICAOF`, `SLAVEOF`, and `KEYS`.
- **Optional PHP Function Hardening:** Setting `ENABLE_SECURITY_HARDENING=true` runs `/etc/entrypoint.d/99-harden-security.sh` (`scripts/harden-security.sh`) to write `/tmp/stratum-php.d/99-stratum-security.ini` safely under `read_only: true` and disable `exec`, `passthru`, `shell_exec`, `system`, `proc_open`, `popen`, and `show_source` (verified at runtime in CI).
- **Pinned Versioning:** Zero `:latest` tags in `Dockerfile`, `docker-compose.yml`, or `.env.example`, automated via `renovate.json` and audited via Hadolint, Trivy, Gitleaks, and Actionlint. See [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md) for upstream image licenses.

---

## 3. Shared Responsibility Scope

Stratum guarantees network isolation between separate organizations (`stratum_${TENANT_ORG}_internal`), edge perimeter filtering (`DOCKER-USER` + per-org `cloudflared` confinement + Central NPM on `stratum_dmz`), and container baseline hardening. When deploying `delegated` mode where multiple applications share `stratum_${TENANT_ORG}_internal`, **operators assume shared responsibility for intra-organization lateral movement** and should enforce least-privilege per-service DB (`<org>_<service>`) and Valkey prefix credentials or deploy sensitive workloads under **`isolated`** mode.

---

## 4. Reporting a Vulnerability

If you discover any security-related issues in this deployment template, please email **security@isora.com.co** instead of using the public issue tracker. Reports are reviewed on a voluntary, best-effort basis (community open-source project; no commercial SLA) and handled via coordinated disclosure.
