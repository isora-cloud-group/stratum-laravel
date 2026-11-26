# Stratum-Laravel · Enterprise Workload Architecture
*(PHP 8.4 · Laravel 11/12+ · Three-Mode Explicit Profiles)*

> **"Isolation by design, not by discipline."**
>
> 📖 **[Step-by-Step Operations and Deployment Manual](docs/MANUAL_DE_USO.md)** · 📜 **[Third-Party Notices & Licenses](THIRD-PARTY-NOTICES.md)**

[![Platform](https://img.shields.io/badge/Platform-Stratum%20v3.1-4f46e5?style=for-the-badge&logo=docker&logoColor=white)](https://github.com/isora-cloud-group/stratum-core)
[![Architect & Designer](https://img.shields.io/badge/Architect%20%26%20Designer-Sandra%20Gabriela%20Puerto%20Torres%20(SGPT)-f59e0b?style=for-the-badge&logo=shield&logoColor=white)](https://www.linkedin.com/in/sandra-puerto/)
[![Umbrella Organization](https://img.shields.io/badge/Umbrella%20Org-Isora%20Cloud%20Group-0ea5e9?style=for-the-badge&logo=cloud&logoColor=white)](https://stratum.isora.com.co)
[![PHP](https://img.shields.io/badge/PHP-8.4%20(ServerSideUp)-777BB4?style=for-the-badge&logo=php&logoColor=white)](https://www.php.net/)
[![Cache](https://img.shields.io/badge/Cache-Valkey%208.1%20ACL%20(BSD--3)-dc2626?style=for-the-badge&logo=linux&logoColor=white)](#4-valkey-81-migration--nominative-trademark-notice)
[![Security](https://img.shields.io/badge/Security-Zero%20Public%20Ports%20%7C%20Read--Only-emerald?style=for-the-badge)](SECURITY.md)
[![License](https://img.shields.io/badge/License-Apache--2.0-blue.svg?style=for-the-badge)](LICENSE)

**Product Suite:** Stratum Sovereign Multi-Tenant Architecture  
**Repository:** `stratum-laravel`  
**Component:** `consumer-workload`  
**Pattern:** Stratum Sovereign Consumer (Tier 3)  
**Revision:** 3.1.0  
**Status:** Production (Unattended & Scalable)  

---

## 1. Overview

`stratum-laravel` provides a hardened, production-ready deployment template for **PHP 8.4 / Laravel 11/12+** workloads operating as a **Tier 3 Consumer Workload** within the Stratum Architecture. Isolation is enforced through **Linux kernel network namespaces and `DOCKER-USER` netfilter firewall rules** rather than operational discipline alone. Whether you run one organization or many, each organization deploys as a `stratum-org` island.

Core architectural invariants enforced in `v3.1.0`:
- **Three Exclusive Deployment Modes (`delegated`, `isolated`, `test`):** Every service in `docker-compose.yml` explicitly declares `profiles:`. No unprofiled services exist, and legacy profiles (`multi-org*`, `unique-org*`, `standalone`, `all`) are removed.
- **Zero Public Ports (`0.0.0.0` / `::` Prohibited):** Production services (`delegated`, `isolated`) bind zero host ports (`ADR-0007`). Local `--profile test` binds strictly to `127.0.0.1:${APP_LOCAL_PORT:-8000}:80` for development and CI.
- **Read-Only Root Filesystem & Rootless Execution:** Web and worker containers run as unprivileged `www-data` (`UID 82`), `read_only: true`, `cap_drop: [ALL]`, `no-new-privileges:true`, bounded `tmpfs` scratch mounts, and shared persistent `laravel_storage` volume.
- **Sovereign Valkey 8.1 ACL Engine (`BSD-3-Clause`):** Replaces legacy Redis everywhere (`delegated` uses Org Valkey with prefix-scoped ACL `<org>_<app>`; `isolated`/`test` boot dedicated `valkey/valkey:8.1-alpine`, `user: "999:1000"`, `user default off`, `user healthcheck -@all +ping`, and prefix-scoped app ACL).
- **Uniform Tier 3 Environment Contract (1:1 Parity):** Uses standardized `APP_PROJECT`, `TENANT_ORG`, `APP_PORT`, `DB_*`, and `CACHE_*` (`CACHE_USER`, `CACHE_PREFIX`) variables while bridging Laravel's native `DB_DATABASE`/`DB_USERNAME`/`REDIS_*` compatibility variables inside Compose.

---

## 2. Three Deployment Modes & Profiles

| Mode | Web Profile | Worker Profile | Networks Attached (Web) | Persistence & Cache Location | Host Ports |
|---|---|---|---|---|---|
| **1. Delegated** | `delegated` | `delegated-worker` | `tenant_network` (`stratum_${TENANT_ORG}_internal`) | Central DB (`stratum-database-nginx:5432` via org router) + Org Valkey (`valkey:6379`) | None |
| **2. Isolated** | `isolated` | `isolated-worker` | `tenant_network` + `app_internal` (`internal: true`) | Private `postgres` + `valkey` confined strictly to `app_internal` | None |
| **3. Test (Dev/CI)** | `test` | `test-worker` | `app_internal` (`internal: true`) + `test_local` (`enable_icc=false`) | Private `postgres` + `valkey` confined strictly to `app_internal` | `127.0.0.1:${APP_LOCAL_PORT:-8000}:80` |

> **Optional Outbound Internet Access (Off by Default):** `stratum-laravel` requires zero outbound internet at runtime (Composer and Vite/Node run exclusively during multi-stage Docker builds). If your custom Laravel application legitimately requires runtime outbound HTTPS/SMTP, attach **only the active `delegated` or `isolated` web service** to `stratum_outbound` (`enable_icc=false`, `DOCKER-USER` restricted) via the override file:
> ```bash
> docker compose -f docker-compose.yml -f docker-compose.outbound.yml --profile delegated up -d
> ```

---

## 3. Architecture & Topology

```mermaid
flowchart TD
    CF["Cloudflare Zero Trust Tunnel (stratum-org/tunnel)"]
    BAY["Org Bay: stratum_${TENANT_ORG}_ingress (/28 pool, internal: true)"]
    NPM["Central NPM (stratum-core/gateway @ stratum_dmz 10.201.0.10)"]
    Router["nginx-org-boundary (stratum-org)"]
    CoreDB["stratum-database-core (stratum_dmz -> stratum_database_internal)"]

    subgraph KernelFW ["Linux Kernel: Network Namespaces + DOCKER-USER"]
        subgraph OrgNet ["tenant_network: stratum_${TENANT_ORG}_internal (internal: true)"]
            OrgValkey[("Org Valkey 8.1 ACL (~org_app:*)")]
            AppDel["app-delegated :80"]
            WorkerDel["worker-delegated"]
            AppIso["app-isolated :80"]
        end

        subgraph AppPriv ["app_internal: stratum_${APP_PROJECT}_internal (internal: true)"]
            PrivPG[("Isolated PostgreSQL 16")]
            PrivVK[("Isolated Valkey 8.1 ACL")]
            WorkerDed["worker-dedicated"]
        end
    end

    CF --> BAY --> NPM -->|"stratum_dmz"| Router
    Router --> AppDel
    Router --> AppIso
    AppDel --> OrgValkey
    WorkerDel --> OrgValkey
    AppDel -->|":5432"| Router --> CoreDB
    WorkerDel -->|":5432"| Router --> CoreDB
    AppIso --> PrivPG
    AppIso --> PrivVK
    WorkerDed --> PrivPG
    WorkerDed --> PrivVK
```

---

## 4. Valkey 8.1 Migration & Nominative Trademark Notice

> [!WARNING]
> **Mandatory Queue Drain Before Migrating from Legacy Redis to Valkey 8.1:**  
> Stratum configures the in-memory broker without disk persistence (`--save "" --appendonly no` per `ADR-0003` / `ADR-0005`). Before replacing an existing Redis container with **Valkey 8.1** (`valkey/valkey:8.1-alpine`, BSD-3-Clause), **enable Laravel maintenance mode (`php artisan down`), drain all pending Laravel Queues and jobs to completion, and close active sessions gracefully** before stopping Redis and starting Valkey.

**Nominative Trademark Fair Use (Redis®):**  
Laravel's `phpredis` driver and internal compatibility aliases (`REDIS_CLIENT=phpredis`, `REDIS_HOST`, `REDIS_PORT`, `REDIS_USERNAME`, `REDIS_PASSWORD`, `REDIS_PREFIX`, `REDISCLI_AUTH`, and network alias `redis`) retain `REDIS_*` identifiers **strictly in a nominative, descriptive sense** to denote RESP2/RESP3 wire-protocol compatibility when connecting to **Valkey 8.1**. Operators configure `CACHE_HOST`, `CACHE_PORT`, `CACHE_USER`, `CACHE_PASSWORD`, and `CACHE_PREFIX` in `.env`.

---

## 5. Configuration Reference (`.env.example`)

| Variable | Description | Default / Example | Required |
|---|---|---|---|
| `APP_PROJECT` | Project slug used for container/network naming & DB/ACL derivation | `laravel` | **Yes** |
| `TENANT_ORG` | Organization slug (`stratum_${TENANT_ORG}_internal` in `delegated` / `isolated`; default `tenant` in `test`) | `tenant` | `delegated` / `isolated` |
| `APP_PORT` | Internal container HTTP port | `80` | **Yes** |
| `APP_LOCAL_PORT` | Loopback port on `127.0.0.1` used ONLY by `--profile test` | `8000` | `test` |
| `APP_KEY` | Laravel 32-byte AES encryption key (`base64:...`) | *(generate)* | **Yes** |
| `TENANT_NETWORK` | External org network override (leave empty to derive `stratum_${TENANT_ORG}_internal`) | `""` | No |
| `APP_INTERNAL_NETWORK` | Private engine network override (`internal: true`) | `""` | No |
| `APP_TEST_NETWORK` | Loopback bridge override used only in `test` mode (`enable_icc: false`) | `""` | No |
| `DB_CONNECTION` | Database driver (`pgsql`) | `pgsql` | **Yes** |
| `DB_HOST` | `stratum-database-nginx` in `delegated`; overridden to `postgres` in `isolated` / `test` | `stratum-database-nginx` | **Yes** |
| `DB_PORT` | Database port | `5432` | **Yes** |
| `DB_NAME` / `DB_USER` | Provisioned database & role (`<org>_<project>`) | `tenant_laravel` | **Yes** |
| `DB_PASSWORD` | Database password | *(set secret)* | **Yes** |
| `CACHE_HOST` / `CACHE_PORT` | Valkey broker hostname & port (`valkey:6379`) | `valkey` / `6379` | **Yes** |
| `CACHE_USER` / `CACHE_PREFIX` | Valkey ACL username (`<org>_<project>`) & key prefix (`<org>_<project>:`) | `tenant_laravel` / `tenant_laravel:` | **Yes** |
| `CACHE_PASSWORD` | Valkey ACL app password | *(set secret)* | **Yes** |
| `VALKEY_HEALTHCHECK_PASSWORD` | Dedicated healthcheck-only ACL password (`-@all +ping`; never equals `CACHE_PASSWORD`) | *(set secret)* | `isolated` / `test` |
| `STRATUM_CACHE_IMAGE` / `STRATUM_CACHE_VERSION` | Pinned Valkey image & tag | `valkey/valkey` / `8.1-alpine` | **Yes** |
| `POSTGRES_IMAGE` / `POSTGRES_VERSION` | Pinned PostgreSQL image & tag | `postgres` / `16-alpine` | **Yes** |

---

## 6. Security Controls & Shared Responsibility

### 6.1 Implemented Hardening Controls
1. **Unprivileged Execution & Read-Only Rootfs:** Runs under `www-data` (`UID 82`), `read_only: true`, `cap_drop: [ALL]`, `no-new-privileges:true`, and bounded `tmpfs` mounts (`/tmp`, `/run`, `/var/cache/nginx`, `/var/log/nginx`, `/var/www/html/bootstrap/cache`).
2. **Pre-Rendered Nginx Configs:** `Dockerfile` pre-renders Nginx configs with `NGINX_LISTEN_IP_PROTOCOL=ipv4` and `APP_PORT` during build and sets `DISABLE_DEFAULT_CONFIG=true` so runtime containers never write to `/etc/nginx`.
3. **Optional PHP Hardening (`ENABLE_SECURITY_HARDENING=true`):** `scripts/harden-security.sh` writes `/tmp/stratum-php.d/99-stratum-security.ini` (loaded via `PHP_INI_SCAN_DIR`) inside writable `/tmp` `tmpfs` to disable `exec`, `passthru`, `shell_exec`, `system`, `proc_open`, `popen`, and `show_source` (covered by live CI assertion).
4. **Valkey 8.1 ACLs & PostgreSQL SCRAM-SHA-256:** Dedicated Valkey runs as `999:1000` with `/tmp/users.acl` (`0600`), `user default off`, dedicated `healthcheck` (`-@all +ping`), and prefix-scoped app user blocking `ACL`, `CONFIG`, `MODULE`, `DEBUG`, `SHUTDOWN`, `SAVE`, `BGSAVE`, `BGREWRITEAOF`, `REPLICAOF`, `SLAVEOF`, and `KEYS`; PostgreSQL enforces `scram-sha-256`.

### 6.2 Shared Responsibility Model
Stratum enforces inter-organization isolation via **Linux kernel network namespaces (`internal: true`)**, Central NPM / org-router boundaries, `DOCKER-USER` kernel egress firewall rules, and container hardening. In **`delegated`** deployments where sibling applications of the same organization share `stratum_${TENANT_ORG}_internal`, **operators assume shared responsibility for intra-organization lateral movement** and should enforce least-privilege per-service DB (`<org>_<service>`) and Valkey prefix ACL credentials or deploy high-risk workloads under **`isolated`** mode.

---

## 7. Architecture, Governance & License

* **Architecture & Systems Design:** Sandra Gabriela Puerto Torres (SGPT) *(architect and designer; not the code creator)*
* **Umbrella Organization:** Isora Cloud Group (ICG) *(non-commercial project organization; released freely to the community)*
* **Code Generation & AI Engineering:** Google Antigravity AI · DeepSeek *(initial v1 code generation)*
* **Websites:** [https://stratum.isora.com.co](https://stratum.isora.com.co) · [https://sandrapuerto.com](https://sandrapuerto.com)
* **General Inquiries:** [contact@isora.com.co](mailto:contact@isora.com.co) · **Security:** [security@isora.com.co](mailto:security@isora.com.co) · **Legal:** [legal@isora.com.co](mailto:legal@isora.com.co)
* **License:** Open-source under the **Apache License, Version 2.0 (Apache-2.0)**. See [LICENSE](LICENSE) and [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).

---

## 8. Legal Disclaimer & Trademarks Notice

> **IMPORTANT LEGAL NOTICE / AVISO LEGAL:**  
> **No Guarantee of Outcome (Obligación de medio, no de resultado):**  
> `stratum-laravel` provides reference deployment manifests, container definitions, and architecture patterns on an **"AS IS"** and **"AS AVAILABLE"** basis, without warranties of any kind. Architectural isolation via Linux kernel network namespaces and `DOCKER-USER` reduces exposure but does not eliminate application-level vulnerabilities in custom code. Operators remain exclusively responsible for validating application code security, managing backups, and protecting credentials.

**Laravel®** is a registered trademark of Taylor Otwell. **PHP®**, **Docker®**, **Nginx®**, **PostgreSQL®**, **Valkey™**, and **Redis®** (referenced strictly nominatively for RESP2/RESP3 protocol compatibility) are trademarks of their respective owners.
