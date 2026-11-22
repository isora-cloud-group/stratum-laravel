# Stratum-Laravel · Enterprise Workload Architecture
*(PHP 8.4 · Laravel 11/12+ · Five-Scenario Explicit Profiles)*

> **"Isolation by design, not by discipline."**
>
> 📖 **[Step-by-Step Operations and Deployment Manual](docs/MANUAL_DE_USO.md)** · 📜 **[Third-Party Notices & Licenses](THIRD-PARTY-NOTICES.md)**

[![Platform](https://img.shields.io/badge/Platform-Stratum%20v3.0-4f46e5?style=for-the-badge&logo=docker&logoColor=white)](https://github.com/isora-cloud-group/stratum-core)
[![Author](https://img.shields.io/badge/Copyright%20%26%20Architect-Sandra%20Gabriela%20Puerto%20Torres%20(SGPT)-f59e0b?style=for-the-badge&logo=shield&logoColor=white)](https://sandrapuerto.com)
[![Distributor](https://img.shields.io/badge/Distributor-Isora%20Cloud%20Group-0ea5e9?style=for-the-badge&logo=cloud&logoColor=white)](https://stratum.isora.com.co)
[![PHP](https://img.shields.io/badge/PHP-8.4%20(ServerSideUp)-777BB4?style=for-the-badge&logo=php&logoColor=white)](https://www.php.net/)
[![Cache](https://img.shields.io/badge/Cache-Valkey%208.1%20ACL%20(BSD--3)-dc2626?style=for-the-badge&logo=linux&logoColor=white)](#4-valkey-81-migration--nominative-trademark-notice)
[![Security](https://img.shields.io/badge/Security-Zero%20Public%20Ports%20%7C%20Read--Only-emerald?style=for-the-badge)](SECURITY.md)
[![License](https://img.shields.io/badge/License-Apache--2.0-blue.svg?style=for-the-badge)](LICENSE)

**Product Suite:** Stratum Sovereign Multi-Tenant Architecture  
**Repository:** `stratum-laravel`  
**Component:** `consumer-workload`  
**Pattern:** Stratum Sovereign Consumer (Tier 3)  
**Revision:** 3.0.0  
**Status:** Production (Unattended & Scalable)  

---

## 1. Overview

`stratum-laravel` provides a hardened, production-ready deployment template for **PHP 8.4 / Laravel 11/12+** workloads operating as a **Tier 3 Consumer Workload** within the Stratum Architecture. Isolation is enforced through **Linux kernel network namespaces and `DOCKER-USER` netfilter firewall rules** rather than operational discipline alone.

Core architectural invariants enforced in `v3.0.0`:
- **Explicit Five-Scenario Profiles (Zero Unprofiled Services):** Every service in `docker-compose.yml` explicitly declares `profiles:`. The legacy `all` profile is removed so no scenario boots unintended services or attaches across incompatible network planes.
- **Zero Public Ports (`0.0.0.0` / `::` Prohibited):** Production services never bind host ports (`ADR-0007`). The sole authorized exception is `--profile standalone`, which binds `127.0.0.1:${APP_LOCAL_PORT:-8080}:80` strictly on loopback for local development.
- **Read-Only Root Filesystem & Rootless Execution:** Web and worker containers run as unprivileged `www-data` (`UID 82`), `read_only: true`, `cap_drop: [ALL]`, `no-new-privileges:true`, bounded `tmpfs` scratch mounts, and shared persistent `laravel_storage` volume.
- **Sovereign Valkey 8.1 ACL Engine (`BSD-3-Clause`):** Replaces legacy Redis in `*-dedicated` and `standalone` modes (`valkey/valkey:8.1-alpine`, `user: "999:1000"`, `--aclfile /tmp/users.acl`), disabling high-risk administrative commands.
- **Uniform Tier 3 Environment Contract:** Uses standardized `APP_PROJECT`, `TENANT_ORG`, `APP_PORT`, `DB_*`, and `CACHE_*` variables across all Stratum workloads while bridging Laravel's native `DB_DATABASE`/`DB_USERNAME`/`REDIS_*` compatibility variables inside Compose.

---

## 2. Five Deployment Scenarios & Profiles

| Scenario | Web Profile | Worker Profile | Networks Attached (Web) | Persistence & Cache Location | Host Ports |
|---|---|---|---|---|---|
| **1. Multi-Org** | `multi-org` | `multi-org-worker` | `tenant_network` (`stratum_${TENANT_ORG}_internal`) | Central DB (`stratum-database-nginx:5432`) + Org Valkey (`valkey:6379`) | None |
| **2. Multi-Org Dedicated** | `multi-org-dedicated` | `multi-org-dedicated-worker` | `tenant_network` + `app_internal` (`internal: true`) | Private `postgres` + `valkey` confined to `app_internal` | None |
| **3. Unique-Org** | `unique-org` | `unique-org-worker` | `stratum_applications` (alias `app-${APP_PROJECT:-laravel}`) | Central DB (`stratum-database-nginx:5432`) + `database` cache/session/queue defaults | None |
| **4. Unique-Org Dedicated** | `unique-org-dedicated` | `unique-org-dedicated-worker` | `stratum_applications` (alias `app-${APP_PROJECT:-laravel}`) + `app_internal` | Private `postgres` + `valkey` confined to `app_internal` | None |
| **5. Standalone (Dev)** | `standalone` | `standalone-worker` | `app_internal` (`internal: true`) only | Private `postgres` + `valkey` confined to `app_internal` | `127.0.0.1:${APP_LOCAL_PORT:-8080}:80` |

> **Optional Outbound Internet Access (Off by Default):** `stratum-laravel` requires zero outbound internet at runtime (Composer and Vite/Node run exclusively during multi-stage Docker builds). If your custom Laravel application legitimately requires runtime outbound HTTPS/SMTP (e.g., payment gateways or transactional mail), attach **only the active web service** to `stratum_outbound` (`enable_icc=false`, `DOCKER-USER` restricted) via the override file:
> ```bash
> docker compose -f docker-compose.yml -f docker-compose.outbound.yml --profile <scenario> up -d
> ```

---

## 3. Architecture & Topologies

### 3.1 Multi-Org & Multi-Org Dedicated (`stratum-org` Perimeter)

```mermaid
flowchart TD
    CF["Cloudflare Zero Trust Edge (7844/udp+tcp)"]
    subgraph KernelFW ["Linux Kernel: Network Namespaces + DOCKER-USER"]
        ING["stratum_${TENANT_ORG}_ingress (internal: true)"]
        Router["nginx-org-boundary (stratum-org)"]
        CoreDB["stratum-database-core (stratum_dmz -> blind)"]

        subgraph OrgNet ["stratum_${TENANT_ORG}_internal (internal: true)"]
            OrgValkey[("Org Valkey 8.1 ACL")]
            AppStd["app-multi-org :80"]
            AppDed["app-multi-org-dedicated :80"]
        end

        subgraph AppPriv ["app_internal: stratum_${APP_PROJECT}_internal (internal: true)"]
            PrivPG[("Dedicated PostgreSQL 16")]
            PrivVK[("Dedicated Valkey 8.1 ACL")]
            PrivWorker["worker-dedicated"]
        end
    end

    CF --> ING --> Router
    Router --> AppStd
    Router --> AppDed
    AppStd --> OrgValkey
    AppStd -->|":5432"| Router --> CoreDB
    AppDed --> PrivPG
    AppDed --> PrivVK
    PrivWorker --> PrivPG
    PrivWorker --> PrivVK
```

### 3.2 Unique-Org & Unique-Org Dedicated (`stratum-core/gateway` Gatekeeper)

```mermaid
flowchart TD
    CF["Cloudflare Zero Trust Tunnel (stratum-core/gateway)"]
    NPM["Nginx Proxy Manager (gateway_internal <-> stratum_dmz)"]
    GK["stratum-apps-gatekeeper (:8080 allow DMZ | :5432 L4)"]
    CoreDB["stratum-database-core (stratum_dmz -> blind)"]

    subgraph AppsNet ["stratum_applications (internal: true)"]
        AppU["app-unique-org :80<br/>alias: app-${APP_PROJECT:-laravel}"]
        AppUD["app-unique-org-dedicated :80<br/>alias: app-${APP_PROJECT:-laravel}"]
    end

    subgraph AppPriv ["app_internal (internal: true)"]
        PrivPG[("Dedicated PostgreSQL 16")]
        PrivVK[("Dedicated Valkey 8.1 ACL")]
        PrivWorker["worker-dedicated"]
    end

    CF --> NPM --> GK
    GK -->|"X-Stratum-Upstream: app-${APP_PROJECT}"| AppU
    GK -->|"X-Stratum-Upstream: app-${APP_PROJECT}"| AppUD
    AppU -->|":5432"| GK --> CoreDB
    AppUD --> PrivPG
    AppUD --> PrivVK
    PrivWorker --> PrivPG
    PrivWorker --> PrivVK
```

---

## 4. Valkey 8.1 Migration & Nominative Trademark Notice

> [!WARNING]
> **Mandatory Queue Drain Before Migrating from Legacy Redis to Valkey 8.1:**  
> Stratum configures the in-memory broker without disk persistence (`--save "" --appendonly no` per `ADR-0003` / `ADR-0005`). Before replacing an existing Redis container with **Valkey 8.1** (`valkey/valkey:8.1-alpine`, BSD-3-Clause), **enable Laravel maintenance mode (`php artisan down`), drain all pending Laravel Queues and jobs to completion, and close active sessions gracefully** before stopping Redis and starting Valkey.

**Nominative Trademark Fair Use (Redis®):**  
Laravel's `phpredis` driver and internal compatibility aliases (`REDIS_CLIENT=phpredis`, `REDIS_HOST`, `REDIS_PORT`, `REDIS_PASSWORD`, `REDISCLI_AUTH`, and network alias `redis`) retain `REDIS_*` identifiers **strictly in a nominative, descriptive sense** to denote RESP2/RESP3 wire-protocol compatibility when connecting to **Valkey 8.1**. Operators configure the uniform external variables `CACHE_HOST`, `CACHE_PORT`, and `CACHE_PASSWORD` in `.env`.

---

## 5. Configuration Reference (`.env.example`)

| Variable | Description | Default / Example | Required |
|---|---|---|---|
| `APP_PROJECT` | Project slug (creates `app-${APP_PROJECT}` alias in `unique-org*`) | `laravel` | **Yes** |
| `TENANT_ORG` | Organization slug (`stratum_${TENANT_ORG}_internal` in `multi-org*`; optional in `unique-org*` / `standalone`) | `tenant` | `multi-org*` |
| `APP_PORT` | Internal container HTTP port | `80` | **Yes** |
| `APP_LOCAL_PORT` | Loopback port on `127.0.0.1` used ONLY by `--profile standalone` | `8000` | `standalone` |
| `APP_KEY` | Laravel 32-byte AES encryption key (`base64:...`) | *(generate)* | **Yes** |
| `TENANT_NETWORK` | External org network override (leave empty to derive `stratum_${TENANT_ORG}_internal`) | `""` | No |
| `STRATUM_APPLICATIONS_NETWORK` | Shared `unique-org` network provisioned by `stratum-core/gateway` | `stratum_applications` | `unique-org*` |
| `APP_INTERNAL_NETWORK` | Private dedicated network override (`internal: true`) | `stratum_${APP_PROJECT}_internal` | No |
| `DB_CONNECTION` | Database driver (`pgsql`) | `pgsql` | **Yes** |
| `DB_HOST` | Database hostname (`stratum-database-nginx` in standard; overridden to `postgres` in `*-dedicated` / `standalone`) | `stratum-database-nginx` | **Yes** |
| `DB_PORT` | Database port | `5432` | **Yes** |
| `DB_NAME` / `DB_USER` | Provisioned database & role (`<org>_<project>`) | `tenant_laravel` | **Yes** |
| `DB_PASSWORD` | Database password | *(set secret)* | **Yes** |
| `CACHE_HOST` / `CACHE_PORT` | Valkey broker hostname & port (`valkey:6379`) | `valkey` / `6379` | No |
| `CACHE_PASSWORD` | Valkey ACL password (optional in `unique-org`; required in `*-dedicated` / `standalone`) | *(set secret)* | Dedicated/Standalone |
| `STRATUM_CACHE_IMAGE` / `STRATUM_CACHE_VERSION` | Pinned Valkey image & tag | `valkey/valkey` / `8.1-alpine` | **Yes** |
| `POSTGRES_IMAGE` / `POSTGRES_VERSION` | Pinned PostgreSQL image & tag | `postgres` / `16-alpine` | **Yes** |

---

## 6. Security Controls & Shared Responsibility

### 6.1 Implemented Hardening Controls
1. **Unprivileged Execution & Read-Only Rootfs:** Runs under `www-data` (`UID 82`), `read_only: true`, `cap_drop: [ALL]`, `no-new-privileges:true`, and bounded `tmpfs` mounts (`/tmp`, `/run`, `/var/cache/nginx`, `/var/log/nginx`, `/var/www/html/bootstrap/cache`).
2. **Pre-Rendered Nginx Configs:** `Dockerfile` pre-renders Nginx configs with `NGINX_LISTEN_IP_PROTOCOL=ipv4` and `APP_PORT` during build and sets `DISABLE_DEFAULT_CONFIG=true` so runtime containers never write to `/etc/nginx`.
3. **Optional PHP Hardening (`ENABLE_SECURITY_HARDENING=true`):** `scripts/harden-security.sh` safely writes `/tmp/stratum-php.d/99-stratum-security.ini` (loaded via `PHP_INI_SCAN_DIR`) inside the writable `/tmp` `tmpfs` to disable `exec`, `passthru`, `shell_exec`, `system`, `proc_open`, `popen`, and `show_source`.
4. **Valkey 8.1 ACLs & PostgreSQL SCRAM-SHA-256:** Dedicated Valkey runs as `999:1000` with `/tmp/users.acl` (`0600`) blocking `ACL`, `CONFIG`, `MODULE`, `DEBUG`, `SHUTDOWN`, `SAVE`, `BGSAVE`, `BGREWRITEAOF`, `REPLICAOF`, and `SLAVEOF`; PostgreSQL enforces `scram-sha-256`.

### 6.2 Shared Responsibility Model
Stratum enforces inter-organization isolation via **Linux kernel network namespaces (`internal: true`)**, edge perimeter controls, `DOCKER-USER` kernel firewall rules, and container hardening. In standard `multi-org` and `unique-org` deployments where multiple applications share `stratum_${TENANT_ORG}_internal` or `stratum_applications`, **operators assume shared responsibility for intra-segment lateral movement risk**. Use least-privilege per-service database credentials (`<org>_<service>`) and deploy high-risk workloads with **`multi-org-dedicated`** or **`unique-org-dedicated`**.

---

## 7. Author, Governance & License

* **Authorship & Systems Architecture:** Sandra Gabriela Puerto Torres (SGPT) — sole holder of moral and economic rights.
* **Commercial Brand & Distributor:** Isora Cloud Group (ICG)
* **AI Engineering & Synthesis:** Google Antigravity AI · DeepSeek
* **Websites:** [https://stratum.isora.com.co](https://stratum.isora.com.co) · [https://sandrapuerto.com](https://sandrapuerto.com)
* **General Inquiries:** [contact@isora.com.co](mailto:contact@isora.com.co) · **Security:** [security@isora.com.co](mailto:security@isora.com.co) · **Legal:** [legal@isora.com.co](mailto:legal@isora.com.co)
* **License:** Open-source under the **Apache License, Version 2.0 (Apache-2.0)**. See [LICENSE](LICENSE) and [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).

---

## 8. Legal Disclaimer & Trademarks Notice

> **IMPORTANT LEGAL NOTICE / AVISO LEGAL:**  
> **No Guarantee of Outcome (Obligación de medio, no de resultado):**  
> `stratum-laravel` provides reference deployment manifests, container definitions, and architecture patterns on an **"AS IS"** and **"AS AVAILABLE"** basis, without warranties of any kind. Architectural isolation via Linux kernel network namespaces and `DOCKER-USER` reduces exposure but does not eliminate application-level vulnerabilities in custom code. Operators remain exclusively responsible for validating application code security, managing backups, and protecting credentials.

**Laravel®** is a registered trademark of Taylor Otwell. **PHP®**, **Docker®**, **Nginx®**, **PostgreSQL®**, **Valkey™**, and **Redis®** (referenced strictly nominatively for RESP2/RESP3 protocol compatibility) are trademarks of their respective owners.
