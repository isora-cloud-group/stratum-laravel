# Stratum-Laravel · Enterprise Workload Architecture
*(PHP 8.4 / Laravel 11/12+)*

> *"Isolation by design, not by discipline."*

[![Platform](https://img.shields.io/badge/Platform-Stratum%20Core%20v2.0-4f46e5?style=for-the-badge&logo=docker&logoColor=white)](https://github.com/sandra-puerto/stratum-core)
[![Author](https://img.shields.io/badge/Author-Sandra%20Puerto%20%7C%20Isora-f59e0b?style=for-the-badge&logo=linkedin&logoColor=white)](https://stratum.isora.com.co)
[![PHP](https://img.shields.io/badge/PHP-8.4-777BB4?style=for-the-badge&logo=php&logoColor=white)](https://www.php.net/)
[![Laravel](https://img.shields.io/badge/Laravel-11%2F12-FF2D20?style=for-the-badge&logo=laravel&logoColor=white)](https://laravel.com)
[![Security](https://img.shields.io/badge/Security-Cap--Drop%20%7C%20No--New--Privileges-emerald?style=for-the-badge)](SECURITY.md)
[![License](https://img.shields.io/badge/License-FSL--1.1--Apache--2.0-blue.svg?style=for-the-badge)](LICENSE)

**Product Suite:** Stratum Sovereign Multi-Tenant Architecture  
**Repository:** `stratum-laravel` *(laravel-stratum)*  
**Component:** `consumer-workload`  
**Pattern:** Stratum Sovereign Consumer  
**Revision:** 2.1.0  
**Status:** Production  

---

## 1. Overview

`laravel-stratum` provides an enterprise-ready, hardened deployment setup for **PHP 8.4 / Laravel 11/12+** applications designed to execute as a **pure Tier 3 consumer workload** within the **Stratum-Core Organization Island Architecture**.

It strictly enforces topological isolation:
- **Zero Host Exposure:** 0 ports published on physical host interfaces (`0.0.0.0` or `127.0.0.1`).
- **Isolated Workload Network:** Operates exclusively inside `stratum_${TENANT_ORG}_internal` (`internal: true`). It has **zero direct network route to `stratum_dmz`**.
- **Dual-Gatekeeper Integration:** Inbound HTTP/WebSocket traffic is routed through the **Organization Boundary Router** (`stratum-org`), while relational persistence (PostgreSQL) is accessed via a **Split-Horizon Layer 4 egress forwarder**.
- **Sovereign In-Memory Engine:** Executes a dedicated, in-network Redis instance for cache, session state, and queue processing with active LRU memory eviction.

---

## 2. Architecture & Confinement

Within the Stratum topology, this workload executes strictly inside the tenant organization's private bridge network (`stratum_${TENANT_ORG}_internal`). It does not publish ports to the Docker host; all ingress arrives through the Organization Boundary Router, and all database transactions route to PostgreSQL via the boundary egress proxy.

```mermaid
graph TB
    subgraph OrgNet ["Tenant Private Network: stratum_${TENANT_ORG}_internal"]
        Router["Organization Boundary Router<br/>(stratum-org)"]
        
        subgraph Workload ["Laravel Workload Stack"]
            App["Laravel App :80<br/>stratum-app-${TENANT_ORG}-laravel"]
            Redis["Sovereign Redis :6379<br/>stratum-app-${TENANT_ORG}-laravel-redis"]
            Storage[("Persistent Storage<br/>stratum-${TENANT_ORG}-laravel-storage")]
        end
        
        Router -->|L7 HTTP and WebSocket Ingress| App
        App -->|TCP :6379 Cache and Queues| Redis
        App --- Storage
        App -->|TCP :5432 Split-Horizon Egress| Router
    end
```

---

## 3. Prerequisites

Before deploying this workload, the following platform dependencies and system requirements must be satisfied:

### 3.1 Strict Upward-Only Dependencies (Tier 3 Workload Model)

In accordance with Stratum's **Upward-Only Dependency Model**, this Tier 3 Consumer Workload depends strictly UPWARD on the lower architectural tiers:

1. **[Stratum-Core](https://github.com/sandra-puerto/stratum-core)**  
   The foundational infrastructure layer. Must be running with its centralized persistence tier (PostgreSQL 16 on port 5432) and the shared platform DMZ (`stratum_dmz`).
   
2. **[Stratum-Org](https://github.com/sandra-puerto/stratum-org)**  
   The Organization Island gateway for the tenant. Must be deployed to provision the private tenant bridge network (`stratum_${TENANT_ORG}_internal`), route inbound HTTP traffic, and proxy outbound Layer 4 database connections to `stratum-core`.

3. **[Stratum-CLI](https://github.com/sandra-puerto/stratum-cli)**  
   The administrative orchestration tool used to:
   - Provision the isolated tenant PostgreSQL database: `stratum db create <tenant_slug> <service_slug> --engine postgres`
   - Generate high-entropy cryptographic secrets: `stratum secret generate -l 32`
   - Register the ingress route in the organization boundary router: `stratum route add <tenant_slug> laravel --domain app.<tenant_domain>.com --target laravel:80`

### 3.2 System Requirements

| Requirement | Minimum | Recommended | Notes |
|---|---|---|---|
| **Operating System** | Linux (x86_64 or arm64) | Ubuntu 22.04 LTS / Debian 12 | Kernel with overlay2 support |
| **Docker Engine** | 24.0+ | Latest stable | Must support Compose V2 specification |
| **Docker Compose** | v2.20+ | Latest stable | Compose plugin (`docker compose`) |
| **Host Memory (RAM)** | 1 GB | 2 GB | PHP-FPM worker pool and Redis in-memory cache |
| **Host Disk Space** | 5 GB free | 10 GB free | Application code, uploaded assets, and container images |

---

## 4. Configuration & Deployment

### 4.1 Environment Setup

1. Copy the configuration template:
   ```bash
   cp .env.example .env
   ```

2. Provision the isolated tenant database via `stratum-cli`:
   ```bash
   stratum db create <tenant_slug> <service_slug> --engine postgres
   ```

3. Generate secure cryptographic secrets for `APP_KEY` and `REDIS_PASSWORD`:
   ```bash
   stratum secret generate -l 32 # Copy to REDIS_PASSWORD
   ```

4. Populate `.env` and restrict file permissions:
   ```bash
   chmod 600 .env
   ```

5. Register the ingress virtual host in the organization boundary router:
   ```bash
   stratum route add <tenant_slug> laravel --domain app.<tenant_domain>.com --target laravel:80
   ```

6. Start services:
   ```bash
   docker compose up -d
   ```

---

## 5. Security Controls

- **Rootless Runtime:** PHP-FPM and Nginx processes execute as unprivileged UID `1000` (`www-data`).
- **Process Isolation:** Drops `ALL` Linux capabilities; adds only minimal necessities (`CHOWN`, `DAC_OVERRIDE`, `SETGID`, `SETUID`, `NET_BIND_SERVICE`).
- **Privilege Escalation Prevention:** Enforces `no-new-privileges: true`.
- **OOM Killer Defense:** Redis container enforces `--maxmemory 200mb` and `--maxmemory-policy allkeys-lru` to mitigate silent kernel termination under memory pressure.
- **Resource Limits:** Governed by `pids_limit: 150`, `mem_limit: 1G`, and CPU ceilings.

---

## 6. Author & Ownership

**Stratum-Laravel** was architected and packaged by **Sandra Gabriela Puerto Torres** and is the intellectual property of the author and all her associated brands (including **Isora Cloud Group**).

* **Architecture & Packaging:** Sandra Gabriela Puerto Torres / Isora Cloud Group
* **Websites:** [https://stratum.isora.com.co](https://stratum.isora.com.co) · [https://sandrapuerto.com](https://sandrapuerto.com)
* **General Inquiries:** [contact@isora.com.co](mailto:contact@isora.com.co)
* **Security Operations:** [security@isora.com.co](mailto:security@isora.com.co)
* **Legal & IP:** [legal@isora.com.co](mailto:legal@isora.com.co)

---

## 7. License

This project is licensed under the **Functional Source License, Version 1.1, Apache 2.0 Change License (FSL-1.1-Apache-2.0)**. See the [LICENSE](LICENSE) file for details.

---

## 8. Legal Disclaimer & Trademarks Notice

> **IMPORTANT LEGAL NOTICE / AVISO LEGAL:**  
> **No Guarantee of Outcome (Obligación de medio, no de resultado):**  
> `laravel-stratum` provides reference deployment manifests, container definitions, and architecture patterns for PHP/Laravel applications. It is provided on an **"AS IS"** and **"AS AVAILABLE"** basis, without warranties of any kind, whether express, implied, statutory, or otherwise, including but not limited to the implied warranties of merchantability, fitness for a particular purpose, title, security, or non-infringement.
>
> Architectural isolation and container security settings reduce exposure but do **NOT** guarantee immunity against application-level vulnerabilities (e.g. SQL injection, SSRF, XSS, insecure package dependencies, or broken business logic in custom Laravel application code). Operators remain exclusively responsible for validating application code security, conducting database backups, managing secrets, and securing the hosting platform.

### Trademarks & Nominative Fair Use

**Laravel®** is a registered trademark of Taylor Otwell. **PHP®**, **Docker®**, **Nginx®**, **PostgreSQL®**, and **Redis®** are trademarks of their respective owners. Their mention in this repository is strictly nominative and descriptive under fair use, and does not imply affiliation, sponsorship, or endorsement.
