# Stratum-Laravel · Enterprise Workload Architecture
*(PHP 8.4 · Laravel 11/12+ Latest)*

> **"Isolation by design, not by discipline."**
>
> 📖 **[Step-by-Step Operations and Deployment Manual](docs/MANUAL_DE_USO.md)**

[![Platform](https://img.shields.io/badge/Platform-Stratum%20Core%20v2.2-4f46e5?style=for-the-badge&logo=docker&logoColor=white)](https://github.com/isora-cloud-group/stratum-core)
[![Author](https://img.shields.io/badge/Author-Sandra%20Puerto%20%7C%20Isora-f59e0b?style=for-the-badge&logo=linkedin&logoColor=white)](https://stratum.isora.com.co)
[![PHP](https://img.shields.io/badge/PHP-8.4-777BB4?style=for-the-badge&logo=php&logoColor=white)](https://www.php.net/)
[![Laravel](https://img.shields.io/badge/Laravel-11%2F12%20Latest-FF2D20?style=for-the-badge&logo=laravel&logoColor=white)](https://laravel.com)
[![Security](https://img.shields.io/badge/Security-Pre--Execution%20Hardened-emerald?style=for-the-badge)](SECURITY.md)
[![License](https://img.shields.io/badge/License-Apache--2.0-blue.svg?style=for-the-badge)](LICENSE)

**Product Suite:** Stratum Sovereign Multi-Tenant Architecture  
**Repository:** `stratum-laravel`  
**Component:** `consumer-workload`  
**Pattern:** Stratum Sovereign Consumer (Tier 3)  
**Revision:** 2.2.0  
**Status:** Production (Unattended & Scalable)  

---

## 1. Overview

`stratum-laravel` provides an enterprise-ready, hardened deployment setup for **PHP 8.4 / Laravel 11/12+** applications designed to execute as a **pure Tier 3 consumer workload** within the **Stratum-Core Organization Island Architecture**.

It strictly enforces architectural and security invariants:
- **Zero Host Exposure:** Zero ports published on physical host interfaces (`0.0.0.0` or `127.0.0.1`).
- **Network Confinement:** Operates exclusively inside the tenant organization's bridge network (`stratum_${TENANT_ORG}_internal`) with **zero direct route to `stratum_dmz`**.
- **Dual Operational Modes:** Production connects to the platform persistence tier via `stratum-org`; Standalone mode (`--profile standalone`) provisions dedicated local PostgreSQL 16 and Redis 7 containers for developer isolation.
- **Decoupled Asynchronous Processing:** Optional dedicated background queue worker service (`worker`) managed via `--profile worker` or `--profile all`.
- **Sovereign In-Memory Engine:** Executes a dedicated, in-network Redis 7 instance for caching, session persistence, and queue management with active memory eviction.

---

## 2. Architecture & Topologies

### 2.1 Production Sovereign Topology

In production, the workload attaches strictly to `stratum_${TENANT_ORG}_internal`. Inbound traffic arrives through `stratum-org` and egress queries route to `stratum-core` PostgreSQL via the split-horizon Layer 4 proxy:

```mermaid
flowchart TD
    subgraph DMZ ["Platform DMZ Network (stratum_dmz)"]
        CoreDB["PostgreSQL 16 Relational Engine<br/>(stratum-core)"]
    end

    subgraph OrgIsland ["Tenant Private Network: stratum_${TENANT_ORG}_internal"]
        Router["Organization Boundary Router<br/>(stratum-org)"]
        
        subgraph Workload ["Laravel Workload Cluster"]
            App["Laravel Web App :80<br/>(PHP 8.4-FPM + Nginx)"]
            Worker["Queue Worker<br/>(Artisan CLI)"]
            Redis["Sovereign Redis 7 :6379<br/>(Cache, Sessions, Queues)"]
            Storage[("Persistent Storage<br/>stratum-${TENANT_ORG}-laravel-storage")]
        end
    end

    Router -->|"L7 HTTP / WebSocket Ingress"| App
    App -->|"TCP :6379 State & Cache"| Redis
    Worker -->|"TCP :6379 Job Queue"| Redis
    App -->|"TCP :5432 L4 Egress"| Router
    Worker -->|"TCP :5432 L4 Egress"| Router
    Router -->|"L4 TCP Stream Forwarder"| CoreDB
    App --- Storage
```

### 2.2 Standalone Developer Topology

When launched with `--profile standalone`, the stack spins up local PostgreSQL 16 and Redis 7 containers with persistent volumes:

```mermaid
flowchart LR
    subgraph Host ["Developer Localhost"]
        subgraph StandaloneStack ["Standalone Stack (--profile standalone)"]
            App["Laravel App :80<br/>(PHP 8.4-FPM)"]
            LocalPG["Local PostgreSQL 16 :5432<br/>(postgres_data)"]
            LocalRedis["Local Redis 7 :6379<br/>(redis_data)"]
        end
    end

    App -->|"DB_HOST: postgres"| LocalPG
    App -->|"REDIS_HOST: redis"| LocalRedis
```

### 2.3 End-to-End Request Sequence

```mermaid
sequenceDiagram
    autonumber
    actor Client as External Client
    participant Router as Boundary Router (stratum-org)
    participant Nginx as Web Server (Nginx)
    participant FPM as PHP-FPM 8.4 (Laravel)
    participant Redis as Sovereign Redis 7
    participant DB as PostgreSQL 16 (stratum-core)

    Client->>Router: HTTPS Request (app.example.com)
    Router->>Nginx: Forward HTTP to internal IP :80
    Nginx->>FPM: FastCGI pass (unix socket / TCP)
    FPM->>Redis: Session & Cache lookup (:6379)
    Redis-->>FPM: Session valid, cache hit/miss
    FPM->>Router: SQL query via L4 proxy (:5432)
    Router->>DB: Stream to Central DB (:5432)
    DB-->>Router: Result set
    Router-->>FPM: Forward query results
    FPM-->>Nginx: Rendered HTTP response
    Nginx-->>Router: HTTP 200 OK
    Router-->>Client: HTTPS 200 OK (TLS Terminated)
```

---

## 3. Configuration Reference (.env)

The application is parameterized through `.env`. A complete template is provided in `.env.example`:

| Variable | Description | Default / Example | Required |
|---|---|---|:---:|
| `TENANT_ORG` | Unique tenant slug identifying the island | `tenant` | **Yes** |
| `TZ` | International timezone identifier | `UTC` | **Yes** |
| `APP_NAME` | Display name of the application | `Laravel on Stratum` | No |
| `APP_ENV` | Environment mode (`production`, `staging`, `local`) | `production` | **Yes** |
| `APP_KEY` | Cryptographic master key (base64 32-byte) | `base64:...` | **Yes** |
| `APP_URL` | Canonical public URL for the tenant workload | `https://laravel.example.com` | **Yes** |
| `DB_CONNECTION` | Relational database driver | `pgsql` | **Yes** |
| `DB_HOST` | Database hostname (`stratum-database-nginx` or `postgres`) | `stratum-database-nginx` | **Yes** |
| `DB_PORT` | Database port | `5432` | **Yes** |
| `DB_DATABASE` | Relational database name | `tenant_db` | **Yes** |
| `DB_USERNAME` | Database user credentials | `tenant_user` | **Yes** |
| `DB_PASSWORD` | Cryptographically secure database password | — | **Yes** |
| `REDIS_HOST` | Sovereign Redis hostname | `redis` | **Yes** |
| `REDIS_PORT` | Sovereign Redis port | `6379` | **Yes** |
| `REDIS_PASSWORD` | Sovereign Redis authentication secret | — | **Yes** |
| `LARAVEL_CPU_LIMIT` | Maximum CPU cores allocated to application | `2.0` | No |
| `LARAVEL_MEM_LIMIT` | Maximum RAM allocated to application container | `1G` | No |
| `LARAVEL_MEM_RESERVATION` | Guaranteed minimum RAM allocated | `256M` | No |

---

## 4. Upward-Only Dependencies (Tier 3 Model)

In accordance with Stratum's **Upward-Only Dependency Model**, this Tier 3 Consumer Workload depends strictly UPWARD on the foundational architectural tiers:

1. **[Stratum-Core](https://github.com/isora-cloud-group/stratum-core)**  
   Provides the centralized persistence layer (PostgreSQL 16) and the platform DMZ network (`stratum_dmz`).
2. **[Stratum-Org](https://github.com/isora-cloud-group/stratum-org)**  
   Provides the tenant island boundary router, manages the internal network (`stratum_${TENANT_ORG}_internal`), and operates the split-horizon Layer 4 egress forwarder.
3. **[Stratum-CLI](https://github.com/isora-cloud-group/stratum-cli)**  
   Platform orchestrator used to provision tenant databases and register ingress virtual hosts.

---

## 5. Security Controls & Container Hardening

- **Rootless Execution:** PHP-FPM and Nginx run under unprivileged UID `1000` (`www-data`).
- **Capability Stripping:** Drops `ALL` Linux capabilities; adds only strict minimums (`CHOWN`, `DAC_OVERRIDE`, `SETGID`, `SETUID`, `NET_BIND_SERVICE`).
- **Privilege Escalation Prevention:** Enforces `security_opt: [no-new-privileges:true]`.
- **In-Memory Scratch Space:** Dedicated volatile `/tmp` mounted on `tmpfs` with size bounds.
- **OOM Protection:** Sovereign Redis enforces `--maxmemory 256mb` and `--maxmemory-policy volatile-lru`.

---

## 6. Author & Ownership

* **Architecture & Systems Design:** Sandra Gabriela Puerto Torres / Isora Cloud Group
* **Engineering & Synthesis:** AI-Augmented Engineering (Google Gemini, DeepSeek, Claude)
* **Websites:** [https://stratum.isora.com.co](https://stratum.isora.com.co) · [https://sandrapuerto.com](https://sandrapuerto.com)
* **General Inquiries:** [contact@isora.com.co](mailto:contact@isora.com.co)
* **Security Operations:** [security@isora.com.co](mailto:security@isora.com.co)
* **Legal & IP:** [legal@isora.com.co](mailto:legal@isora.com.co)

---

## 7. License

This project is licensed under the **Apache License, Version 2.0 (Apache-2.0)**. See the [LICENSE](LICENSE) file for details.

---

## 8. Legal Disclaimer & Trademarks Notice

> **IMPORTANT LEGAL NOTICE / AVISO LEGAL:**  
> **No Guarantee of Outcome (Obligación de medio, no de resultado):**  
> `stratum-laravel` provides reference deployment manifests, container definitions, and architecture patterns for PHP/Laravel applications. It is provided on an **"AS IS"** and **"AS AVAILABLE"** basis, without warranties of any kind, whether express, implied, statutory, or otherwise. Architectural isolation reduces exposure but does not eliminate application-level vulnerabilities in custom code. Operators remain exclusively responsible for validating application code security, conducting backups, and managing credentials.

### Trademarks & Nominative Fair Use
**Laravel®** is a registered trademark of Taylor Otwell. **PHP®**, **Docker®**, **Nginx®**, **PostgreSQL®**, and **Redis®** are trademarks of their respective owners. Mention in this repository is strictly nominative and descriptive under fair use.
