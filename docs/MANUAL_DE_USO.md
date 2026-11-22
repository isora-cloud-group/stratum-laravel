# Step-by-Step Operations and Deployment Manual — Stratum-Laravel
### Stratum Sovereign Multi-Tenant Architecture — v3.0.0

> **"Isolation by design, not by discipline."**
>
> *Stratum is a reference architecture and tooling suite engineered to operate tenant workloads with strict isolation through Linux kernel network namespaces and `DOCKER-USER` firewall rules, reducing reliance on operational discipline. Provided on an "as-is" basis.*

**Workload Component:** Web Application Workload (PHP 8.4 / Laravel 11/12+ — Tier 3)  
**Revision:** 3.0.0  
**License:** Apache License, Version 2.0 (Apache-2.0) · [THIRD-PARTY-NOTICES.md](../THIRD-PARTY-NOTICES.md)  
**Author & Ownership:** Sandra Gabriela Puerto Torres (SGPT) / Isora Cloud Group (ICG)  
**AI Engineering:** Google Antigravity AI · DeepSeek  
**Contact & Support:** `contact@isora.com.co` | [https://stratum.isora.com.co](https://stratum.isora.com.co)  

---

## 📋 Table of Contents
1. [Introduction & Five-Scenario Overview](#1-introduction--five-scenario-overview)
2. [Prerequisites & Uniform Environment Setup](#2-prerequisites--uniform-environment-setup)
3. [Step 1: Provisioning Relational Persistence (`multi-org` / `unique-org`)](#3-step-1-provisioning-relational-persistence-multi-org--unique-org)
4. [Step 2: Cryptographic Key Generation (`APP_KEY`)](#4-step-2-cryptographic-key-generation-app_key)
5. [Step 3: Launching by Scenario Profile](#5-step-3-launching-by-scenario-profile)
6. [Step 4: Optional Outbound Internet & Asynchronous Workers](#6-step-4-optional-outbound-internet--asynchronous-workers)
7. [Step 5: Ingress Routing Registration](#7-step-5-ingress-routing-registration)
8. [Step 6: Migrations, Health Probes & Valkey 8.1 Verification](#8-step-6-migrations-health-probes--valkey-81-verification)
9. [Migrating from Legacy Redis to Valkey 8.1](#9-migrating-from-legacy-redis-to-valkey-81)
10. [Shared Responsibility Model](#10-shared-responsibility-model)
11. [Troubleshooting Guide](#11-troubleshooting-guide)

---

## 1. Introduction & Five-Scenario Overview

Every service in `docker-compose.yml` requires an explicit `--profile` (no unprofiled services; legacy `all` removed):

| Profile | Use Case | Web Service | Networks |
|---|---|---|---|
| `--profile multi-org` | Multi-organization server (`stratum-org` + shared DB) | `app-multi-org` | `tenant_network` (`stratum_${TENANT_ORG}_internal`) |
| `--profile multi-org-dedicated` | Multi-org with isolated DB + Valkey per app | `app-multi-org-dedicated` | `tenant_network` + `app_internal` (`internal: true`) |
| `--profile unique-org` | Single-org server (`stratum-core/gateway` + `stratum_applications`) | `app-unique-org` | `stratum_applications` (alias `app-${APP_PROJECT}`) |
| `--profile unique-org-dedicated` | Single-org with isolated DB + Valkey per app | `app-unique-org-dedicated` | `stratum_applications` + `app_internal` (`internal: true`) |
| `--profile standalone` | Local developer workstation (loopback only) | `app-standalone` | `app_internal` + `127.0.0.1:${APP_LOCAL_PORT}:80` |

**Zero Public Ports (`ADR-0007`):** No container may bind `0.0.0.0` or `::`. Only `--profile standalone` binds `127.0.0.1`.

---

## 2. Prerequisites & Uniform Environment Setup

1. Ensure Docker Engine `24.0+` and Compose `v2.20+` are installed.
2. Copy `.env.example` and restrict permissions:
   ```bash
   cp .env.example .env
   chmod 600 .env
   ```
3. Configure `.env` for your scenario:
   ```ini
   APP_PROJECT=laravel
   TENANT_ORG=acme          # Required in multi-org*; optional slug in unique-org* / standalone
   APP_PORT=80
   APP_LOCAL_PORT=8000      # Used ONLY by --profile standalone (127.0.0.1)

   DB_CONNECTION=pgsql
   DB_HOST=stratum-database-nginx
   DB_PORT=5432
   DB_NAME=acme_laravel
   DB_USER=acme_laravel
   DB_PASSWORD=replace_with_strong_database_password
   DB_SSLMODE=prefer

   CACHE_HOST=valkey
   CACHE_PORT=6379
   CACHE_PASSWORD=replace_with_strong_valkey_password
   ```
   *(For `unique-org` without shared Valkey, leave `CACHE_PASSWORD=` empty; `app-unique-org` automatically defaults `CACHE_STORE`, `SESSION_DRIVER`, and `QUEUE_CONNECTION` to `database`.)*

---

## 3. Step 1: Provisioning Relational Persistence (`multi-org` / `unique-org`)

For scenarios consuming centralized `stratum-core/database` (`multi-org` and `unique-org`):
```bash
stratum db create acme laravel --engine postgres
```
Copy the generated `DB_NAME`, `DB_USER`, and `DB_PASSWORD` into `.env`.  
*(Skip this step for `multi-org-dedicated`, `unique-org-dedicated`, and `standalone`, where Compose starts a dedicated `postgres:16-alpine` container inside `app_internal`.)*

---

## 4. Step 2: Cryptographic Key Generation (`APP_KEY`)

Generate a cryptographically random 32-byte Laravel key:
```bash
APP_KEY=$(docker run --rm php:8.4-cli-alpine php -r "echo 'base64:'.base64_encode(random_bytes(32));")
sed -i "s|^APP_KEY=.*|APP_KEY=$APP_KEY|" .env
```

---

## 5. Step 3: Launching by Scenario Profile

Choose **exactly one** scenario profile (never mix conflicting scenarios):

```bash
# Scenario 1: Multi-Org Standard (requires running stratum-org for TENANT_ORG)
docker compose --profile multi-org up -d --build

# Scenario 2: Multi-Org Dedicated (isolated Postgres + Valkey inside app_internal)
docker compose --profile multi-org-dedicated up -d --build

# Scenario 3: Unique-Org Standard (requires stratum-core/gateway --profile unique-org)
docker compose --profile unique-org up -d --build

# Scenario 4: Unique-Org Dedicated (isolated Postgres + Valkey inside app_internal)
docker compose --profile unique-org-dedicated up -d --build

# Scenario 5: Standalone Local Development (127.0.0.1:${APP_LOCAL_PORT}:80)
docker compose --profile standalone up -d --build
```

Verify container status:
```bash
docker compose --profile <scenario> ps
```

---

## 6. Step 4: Optional Outbound Internet & Asynchronous Workers

### 6.1 Decoupled Queue Workers
Start the matching scenario-confined worker alongside the web container:
```bash
# Examples:
docker compose --profile multi-org --profile multi-org-worker up -d
docker compose --profile multi-org-dedicated --profile multi-org-dedicated-worker up -d
docker compose --profile unique-org --profile unique-org-worker up -d
docker compose --profile unique-org-dedicated --profile unique-org-dedicated-worker up -d
docker compose --profile standalone --profile standalone-worker up -d
```
Note that `worker-dedicated` attaches **strictly** to private `app_internal` and never joins `stratum_applications` or `tenant_network`.

### 6.2 Optional Web-Only Outbound Internet (`docker-compose.outbound.yml`)
By default, runtime outbound internet is disabled. When a production web workload requires external API or SMTP egress, provision `stratum_outbound` in `stratum-core` (`scripts/init-core-networks.sh --with-outbound` + `stratum-firewall.sh apply`) and launch with the override file:
```bash
docker compose -f docker-compose.yml -f docker-compose.outbound.yml --profile <scenario> up -d
```
This attaches **only the active web container** (never `postgres`, `valkey`, or workers) to `stratum_outbound`.

---

## 7. Step 5: Ingress Routing Registration

### Option A: Multi-Org (`stratum-org`)
Register the virtual host in the organization's `nginx-org-boundary`:
```bash
stratum route add acme laravel --domain app.acme.example.com --target app-laravel:80
```

### Option B: Unique-Org (`stratum-core/gateway` Gatekeeper + NPM)
Validate the alias on `stratum_applications` and generate the NPM snippet via `stratum-cli`:
```bash
stratum route unique-org laravel --port 80 --domain app.example.com --check
```
In Nginx Proxy Manager (`NPM`), create a Proxy Host forwarding to `stratum-apps-gatekeeper:8080` and add to **Advanced → Custom Nginx Configuration**:
```nginx
proxy_set_header X-Stratum-Upstream "app-laravel";
proxy_set_header X-Stratum-Port "80";
```

---

## 8. Step 6: Migrations, Health Probes & Valkey 8.1 Verification

Replace `app-<scenario>` with your active web service (e.g., `app-multi-org`, `app-unique-org-dedicated`, `app-standalone`):
```bash
# 1. Run Laravel database migrations
docker compose --profile <scenario> exec app-<scenario> php artisan migrate --force

# 2. Verify HTTP endpoints
docker compose --profile <scenario> exec app-<scenario> curl -fsS http://127.0.0.1:80/up
docker compose --profile <scenario> exec app-<scenario> curl -fsS http://127.0.0.1:80/health

# 3. Verify dedicated Valkey 8.1 ACLs (PING succeeds; CONFIG is denied with NOPERM)
docker compose --profile <scenario> exec valkey sh -c 'REDISCLI_AUTH="$VALKEY_PASSWORD" valkey-cli ping'
docker compose --profile <scenario> exec valkey sh -c 'REDISCLI_AUTH="$VALKEY_PASSWORD" valkey-cli CONFIG GET maxmemory'
```
*(Note: `valkey-cli` in Valkey 8.1 consumes `REDISCLI_AUTH` and ignores `VALKEYCLI_AUTH`.)*

---

## 9. Migrating from Legacy Redis to Valkey 8.1

> [!CAUTION]
> **Drain All Active Queues Before Switching from Redis to Valkey:**  
> Because Stratum runs in-memory brokers ephemerally (`--save "" --appendonly no`), **do not stop Redis while jobs or sessions remain in RAM**:
> 1. Run `docker compose exec app-<scenario> php artisan down`.
> 2. Allow queue workers (`queue:work`) to drain all pending jobs completely (`php artisan queue:monitor` / empty queues).
> 3. Stop the legacy Redis container and start the Valkey 8.1 service (`valkey/valkey:8.1-alpine`).
> 4. Run `docker compose exec app-<scenario> php artisan up`.
>
> **Nominative Notice (Redis®):** Client drivers (`phpredis`), environment variables (`REDIS_CLIENT=phpredis`, `REDIS_HOST`, `REDISCLI_AUTH`), and the `redis` alias exist solely in a nominative sense for RESP2/RESP3 protocol compatibility with Valkey.

---

## 10. Shared Responsibility Model

- **Platform Responsibility:** Stratum enforces Linux kernel network namespace boundaries between organizations (`multi-org*`) and tiers (`stratum_dmz`, `stratum_database_internal`), `DOCKER-USER` kernel egress filtering, `read_only: true` rootfs, and Valkey/PostgreSQL baseline hardening.
- **Operator Responsibility:** In shared `multi-org` (`stratum_${TENANT_ORG}_internal`) or `unique-org` (`stratum_applications`) segments, peer apps share an L2/L3 bridge. Operators assume shared responsibility for intra-segment risk and must maintain dedicated per-service DB credentials (`<org>_<service>`), enforce `ENABLE_SECURITY_HARDENING=true` where compatible, or isolate sensitive apps using `*-dedicated` profiles.

---

## 11. Troubleshooting Guide

| Symptom | Probable Cause | Corrective Procedure |
|---|---|---|
| `network stratum_<org>_internal declared as external, but could not be found` | `stratum-org` not started (or wrong profile) | Start `stratum-org` first for `multi-org*`, or switch to `--profile standalone` |
| `network stratum_applications declared as external, but could not be found` | `stratum-core/gateway` not started with `--profile unique-org` | Run `docker compose --profile unique-org up -d` in `stratum-core/gateway` |
| `/health` returns `503 DEGRADED` | `postgres` or `valkey` unreachable or wrong password | Check `DB_HOST`, `DB_NAME`, `DB_USER`, `DB_PASSWORD`, and `CACHE_PASSWORD` in `.env` |
| `ENABLE_SECURITY_HARDENING=true` blocks an Artisan command | `disable_functions` restricts `exec`/`proc_open` | Set `ENABLE_SECURITY_HARDENING=false` in `.env` if your app requires subprocess execution |
| `Read-only file system` in custom Laravel path | App writes outside `/var/www/html/storage`, `/var/www/html/bootstrap/cache`, or `/tmp` | Move runtime temp writes to `/tmp` or `storage/` |
