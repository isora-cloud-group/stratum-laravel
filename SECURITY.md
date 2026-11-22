# Security Policy — Stratum-Laravel

**Repository:** `stratum-laravel`  
**Maintainer / Author:** Sandra Gabriela Puerto Torres (SGPT) / Isora Cloud Group  
**Security Operations:** security@isora.com.co  
**General Contact:** contact@isora.com.co  
**Revision:** 3.0.0  
**Status:** Production  

---

## 1. Supported Versions

This workload template tracks the active security lifecycle of PHP, Laravel, and Stratum v3.0:

| Software / Baseline | Supported Versions | Status |
|---|---|---|
| PHP | 8.4 (pinned `serversideup/php:8.4-fpm-nginx-alpine`) | :white_check_mark: Active |
| Laravel | 11.x, 12.x | :white_check_mark: Active |
| Valkey (Dedicated/Standalone) | 8.1 (`valkey/valkey:8.1-alpine`, BSD-3-Clause) | :white_check_mark: Active |
| PostgreSQL (Dedicated/Standalone) | 16 (`postgres:16-alpine`, `scram-sha-256`) | :white_check_mark: Active |
| Stratum Baseline | 3.0.x | :white_check_mark: Supported |
| Older Releases | < 3.0 | :x: Unsupported |

---

## 2. Security Hardening Measures

- **Zero Public Ports:** Containers never publish ports on `0.0.0.0`, `::`, or public host NICs. Only `--profile standalone` publishes `127.0.0.1:${APP_LOCAL_PORT:-8080}:80` strictly on loopback (`ADR-0007`).
- **Explicit Scenario Profiles:** Every service in `docker-compose.yml` requires an explicit `profiles:` flag (`multi-org`, `multi-org-dedicated`, `unique-org`, `unique-org-dedicated`, `standalone`, plus explicit `*-worker` profiles). Legacy `all` is removed (`ADR-0006`).
- **Linux Kernel Network Namespace Isolation:**
  - `multi-org` connects solely to `stratum_${TENANT_ORG}_internal`.
  - `unique-org` connects solely to `stratum_applications` (reached through `stratum-apps-gatekeeper` with strict `^app-[a-z0-9-]+$` allowlisting).
  - `*-dedicated` and `standalone` confine dedicated `postgres`, `valkey`, and `worker-dedicated` strictly inside private `app_internal` (`internal: true`, `enable_ipv6: false`).
  - Workloads never attach directly to `stratum_dmz`, `stratum_egress`, or `stratum_gateway_internal`.
  - Optional internet egress (`docker-compose.outbound.yml`) is disabled by default and attaches web containers only to `stratum_outbound` (`enable_icc=false`, `DOCKER-USER` filtered).
- **Read-Only Root Filesystem & Tmpfs:** All web, worker, PostgreSQL, and Valkey containers enforce `read_only: true` with bounded `tmpfs` mounts (`nosuid,nodev,noexec` on `/tmp`, `/var/cache/nginx`, `/var/log/nginx`, `/var/www/html/bootstrap/cache`, `/data`, `/var/run/postgresql`; `exec` strictly on `/run` required by `s6-overlay`) and persistent named volume `laravel_storage` for `/var/www/html/storage`.
- **Rootless & Capability Stripping:** Web and worker containers run as unprivileged `www-data` (`UID 82`) with `cap_drop: [ALL]` and `security_opt: [no-new-privileges:true]`.
- **Valkey 8.1 ACL Hardening:** Executes as `user: "999:1000"` (`valkey`) with `/tmp/users.acl` (`chmod 600`) disabling `ACL`, `CONFIG`, `MODULE`, `DEBUG`, `SHUTDOWN`, `SAVE`, `BGSAVE`, `BGREWRITEAOF`, `REPLICAOF`, and `SLAVEOF`, and avoiding CLI password exposure in `ps`/`argv`.
- **Optional PHP Function Hardening:** Setting `ENABLE_SECURITY_HARDENING=true` writes `/tmp/stratum-php.d/99-stratum-security.ini` safely under `read_only: true` to disable `exec`, `passthru`, `shell_exec`, `system`, `proc_open`, `popen`, and `show_source`.
- **Pinned Versioning:** Zero `:latest` tags in `Dockerfile`, `docker-compose.yml`, or `.env.example`, automated via `renovate.json` and audited via Hadolint, Trivy, Gitleaks, and Actionlint. See [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md) for upstream image licenses.

---

## 3. Shared Responsibility Scope

Stratum guarantees network isolation between separate organizations (`stratum_${TENANT_ORG}_internal`), edge perimeter filtering (`DOCKER-USER` + `cloudflared` confinement), and container baseline hardening. When deploying standard `multi-org` or `unique-org` scenarios where multiple applications share `stratum_${TENANT_ORG}_internal` or `stratum_applications`, **operators assume shared responsibility for intra-segment lateral movement** and should enforce least-privilege per-service database roles (`<org>_<service>`) or deploy sensitive workloads under `multi-org-dedicated` / `unique-org-dedicated`.

---

## 4. Reporting a Vulnerability

If you discover any security-related issues in this deployment template, please email **security@isora.com.co** instead of using the public issue tracker. Reports are acknowledged within 48 hours and handled via coordinated disclosure.
