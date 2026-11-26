# Step-by-Step Operations and Deployment Manual — Stratum-Laravel
### Stratum Sovereign Multi-Tenant Architecture — v3.1.0

> **"Isolation by design, not by discipline."**
>
> *Stratum is a reference architecture and tooling suite engineered to operate tenant workloads with strict isolation through Linux kernel network namespaces and `DOCKER-USER` firewall rules, reducing reliance on operational discipline. Provided on an "as-is" basis.*

**Workload Component:** Web Application Workload (PHP 8.4 / Laravel 11/12+ — Tier 3)  
**Revision:** 3.1.0  
**License:** Apache License, Version 2.0 (Apache-2.0) · [THIRD-PARTY-NOTICES.md](../THIRD-PARTY-NOTICES.md)  
**Architect & Designer:** Sandra Gabriela Puerto Torres (SGPT) / Isora Cloud Group (ICG) *(not the code creator)*  
**Code Generation & AI Engineering:** Google Antigravity AI · DeepSeek *(initial v1 code generation)*  
**Contact & Support:** `contact@isora.com.co` | [https://stratum.isora.com.co](https://stratum.isora.com.co)  

---

## 📋 Table of Contents
1. [Introduction & Three-Mode Overview](#1-introduction--three-mode-overview)
2. [Prerequisites & Uniform Environment Setup](#2-prerequisites--uniform-environment-setup)
3. [Step 1: Provisioning Relational DB & Valkey ACL (`delegated`)](#3-step-1-provisioning-relational-db--valkey-acl-delegated)
4. [Step 2: Cryptographic Key Generation (`APP_KEY`)](#4-step-2-cryptographic-key-generation-app_key)
5. [Step 3: Launching by Deployment Mode](#5-step-3-launching-by-deployment-mode)
6. [Step 4: Optional Outbound Internet & Asynchronous Workers](#6-step-4-optional-outbound-internet--asynchronous-workers)
7. [Step 5: Ingress Routing Registration](#7-step-5-ingress-routing-registration)
8. [Step 6: Migrations, Health Probes & Valkey 8.1 Verification](#8-step-6-migrations-health-probes--valkey-81-verification)
9. [Migrating from Legacy Redis to Valkey 8.1](#9-migrating-from-legacy-redis-to-valkey-81)
10. [Shared Responsibility Model](#10-shared-responsibility-model)
11. [Troubleshooting Guide](#11-troubleshooting-guide)

---

## 1. Introduction & Three-Mode Overview

Whether running one organization or multiple organizations, deploy each organization as a **`stratum-org`** island first. Every service in `docker-compose.yml` requires an explicit `--profile` (no unprofiled services exist):

| Profile | Use Case | Web Service | Networks |
|---|---|---|---|
| `--profile delegated` | Standard tenant workload consuming core DB + Org Valkey | `app-delegated` | `tenant_network` (`stratum_${TENANT_ORG}_internal`) |
| `--profile isolated` | Tenant workload with dedicated PostgreSQL + Valkey | `app-isolated` | `tenant_network` + `app_internal` (`internal: true`) |
| `--profile test` | Local developer workstation / CI (loopback only) | `app-test` | `app_internal` + `test_local` (`127.0.0.1:${APP_LOCAL_PORT}:80`) |

**Zero Public Ports (`ADR-0007`):** Production containers never bind `0.0.0.0` or `::`. Only `--profile test` binds `127.0.0.1`.

---

## 2. Prerequisites & Uniform Environment Setup

1. Ensure Docker Engine `24.0+` and Compose `v2.20+` are installed.
2. Copy `.env.example` and restrict permissions:
   ```bash
   cp .env.example .env
   chmod 600 .env
   ```
3. Configure `.env` for your target mode:
   ```ini
   APP_PROJECT=laravel
   TENANT_ORG=acme          # Required in delegated & isolated; default slug in test
   APP_PORT=80
   APP_LOCAL_PORT=8000      # Used ONLY by --profile test (127.0.0.1)

   DB_CONNECTION=pgsql
   DB_HOST=stratum-database-nginx
   DB_PORT=5432
   DB_NAME=acme_laravel
   DB_USER=acme_laravel
   DB_PASSWORD=replace_with_strong_database_password
   DB_SSLMODE=prefer

   CACHE_HOST=valkey
   CACHE_PORT=6379
   CACHE_USER=acme_laravel
   CACHE_PASSWORD=replace_with_strong_valkey_password
   CACHE_PREFIX=acme_laravel:
   VALKEY_HEALTHCHECK_PASSWORD=replace_with_distinct_healthcheck_password
   ```

---

## 3. Step 1: Provisioning Relational DB & Valkey ACL (`delegated`)

For `--profile delegated`, provision least-privilege central PostgreSQL and Org Valkey ACL credentials via `stratum-cli`:
```bash
stratum db create acme laravel --engine postgres
stratum db create acme laravel --engine valkey
```
Copy the generated `DB_NAME`, `DB_USER`, `DB_PASSWORD`, `CACHE_USER`, `CACHE_PASSWORD`, and `CACHE_PREFIX` into `.env`.  
*(For `--profile isolated` and `--profile test`, Compose boots dedicated `postgres:16-alpine` and `valkey:8.1-alpine` inside `app_internal`, creating the prefix-scoped `<CACHE_USER>` and `healthcheck` ACLs automatically—ensure `VALKEY_HEALTHCHECK_PASSWORD` differs from `CACHE_PASSWORD`.)*

---

## 4. Step 2: Cryptographic Key Generation (`APP_KEY`)

Generate a cryptographically random 32-byte Laravel key:
```bash
APP_KEY=$(docker run --rm php:8.4-cli-alpine php -r "echo 'base64:'.base64_encode(random_bytes(32));")
sed -i "s|^APP_KEY=.*|APP_KEY=$APP_KEY|" .env
```

---

## 5. Step 3: Launching by Deployment Mode

Choose **exactly one** exclusive mode profile (never mix `delegated`, `isolated`, and `test`):

```bash
# Mode 1: Delegated (requires running stratum-org for TENANT_ORG + stratum-core)
docker compose --profile delegated up -d --build

# Mode 2: Isolated (requires running stratum-org ingress; private postgres + valkey inside app_internal)
docker compose --profile isolated up -d --build

# Mode 3: Test (local workstation / CI: 127.0.0.1:${APP_LOCAL_PORT}:80)
docker compose --profile test up -d --build
```

Verify container status:
```bash
docker compose --profile <mode> ps
```

---

## 6. Step 4: Optional Outbound Internet & Asynchronous Workers

### 6.1 Mode-Scoped Queue Workers
Start the worker matching your active mode:
```bash
docker compose --profile delegated --profile delegated-worker up -d
docker compose --profile isolated --profile isolated-worker up -d
docker compose --profile test --profile test-worker up -d
```
`worker-dedicated` (`isolated-worker` / `test-worker`) attaches **strictly** to private `app_internal` and never joins `tenant_network`.

### 6.2 Optional Web-Only Outbound Internet (`docker-compose.outbound.yml`)
When `delegated` or `isolated` requires external HTTPS/SMTP egress, ensure `stratum_outbound` is initialized in `stratum-core` (`scripts/init-core-networks.sh --with-outbound` + `stratum-firewall.sh apply`) and launch:
```bash
docker compose -f docker-compose.yml -f docker-compose.outbound.yml --profile delegated up -d
```
Only `app-delegated` or `app-isolated` joins `stratum_outbound` (never `postgres`, `valkey`, workers, or `app-test`).

---

## 7. Step 5: Ingress Routing Registration

Register your workload virtual host inside the organization router (`nginx-org-boundary`) and expose it via Central NPM (`stratum-core/gateway` -> `<org>.example.com` / bay `stratum_<org>_ingress`):
```bash
stratum route add acme laravel --domain app.acme.example.com --target app-laravel:80
```

---

## 8. Step 6: Migrations, Health Probes & Valkey 8.1 Verification

Replace `app-<mode>` with `app-delegated`, `app-isolated`, or `app-test`:
```bash
# 1. Run Laravel database migrations
docker compose --profile <mode> exec app-<mode> php artisan migrate --force

# 2. Verify HTTP endpoints
docker compose --profile <mode> exec app-<mode> curl -fsS http://127.0.0.1:80/up
docker compose --profile <mode> exec app-<mode> curl -fsS http://127.0.0.1:80/health

# 3. Verify dedicated Valkey 8.1 ACLs (in isolated/test)
docker compose --profile <mode> exec valkey sh -c 'REDISCLI_AUTH="$VALKEY_HEALTHCHECK_PASSWORD" valkey-cli --user healthcheck ping'
docker compose --profile <mode> exec valkey sh -c 'REDISCLI_AUTH="$VALKEY_APP_PASSWORD" valkey-cli --user "$VALKEY_APP_USER" CONFIG GET maxmemory'
```
*(Note: `healthcheck` succeeds with `PONG` and is denied any other command; `CONFIG` returns `NOPERM` for `<CACHE_USER>`; `default` user is disabled.)*

---

## 9. Migrating from Legacy Redis to Valkey 8.1

> [!CAUTION]
> **Drain All Active Queues Before Switching from Redis to Valkey:**  
> Because Stratum runs in-memory brokers ephemerally (`--save "" --appendonly no`), **do not stop Redis while jobs or sessions remain in RAM**:
> 1. Run `docker compose --profile <mode> exec app-<mode> php artisan down`.
> 2. Drain all pending jobs completely (`php artisan queue:monitor` / empty queues).
> 3. Stop the legacy Redis container and start Valkey 8.1 (`valkey/valkey:8.1-alpine`).
> 4. Run `docker compose --profile <mode> exec app-<mode> php artisan up`.
>
> **Nominative Notice (Redis®):** Client drivers (`phpredis`), compatibility variables (`REDIS_CLIENT`, `REDIS_HOST`, `REDIS_USERNAME`, `REDIS_PASSWORD`, `REDIS_PREFIX`, `REDISCLI_AUTH`), and network alias `redis` exist solely in a nominative sense for RESP2/RESP3 protocol compatibility with Valkey.

---

## 10. Shared Responsibility Model

- **Platform Responsibility:** Stratum enforces Linux kernel network namespace boundaries between organizations (`stratum_${TENANT_ORG}_internal`) and core tiers (`stratum_dmz`, `stratum_database_internal`), `DOCKER-USER` kernel egress filtering, `read_only: true` rootfs, and Valkey/PostgreSQL baseline hardening.
- **Operator Responsibility:** In `delegated` deployments where peer apps of the same organization share `stratum_${TENANT_ORG}_internal`, operators assume shared responsibility for intra-org lateral movement and must maintain per-service DB (`<org>_<service>`) and Valkey prefix ACL credentials, enable `ENABLE_SECURITY_HARDENING=true` where compatible, or isolate sensitive workloads under `--profile isolated`.

---

## 11. Troubleshooting Guide

| Symptom | Probable Cause | Corrective Procedure |
|---|---|---|
| `network stratum_<org>_internal declared as external, but could not be found` | `stratum-org` not started (or wrong profile) | Start `stratum-org` first for `delegated`/`isolated`, or switch to `--profile test` |
| `/health` returns `503 DEGRADED` | `postgres` or `valkey` unreachable, wrong password, or wrong `CACHE_USER` | Verify `DB_HOST`, `DB_NAME`, `DB_USER`, `DB_PASSWORD`, `CACHE_HOST`, `CACHE_USER`, `CACHE_PASSWORD` in `.env` |
| `WRONGPASS` or `NOPERM` on Valkey | Missing `CACHE_USER`, wrong `CACHE_PREFIX`, or mismatched ACL | Provision/check `<org>_<app>` via `stratum db create <org> <app> -e valkey` (`delegated`) or check `CACHE_*` (`isolated`/`test`) |
| `ENABLE_SECURITY_HARDENING=true` blocks an Artisan command | `disable_functions` restricts `exec`/`proc_open` | Set `ENABLE_SECURITY_HARDENING=false` in `.env` if your app requires subprocess execution |
| `Read-only file system` in custom Laravel path | App writes outside `/var/www/html/storage`, `/var/www/html/bootstrap/cache`, or `/tmp` | Move runtime temp writes to `/tmp` or `storage/` |
