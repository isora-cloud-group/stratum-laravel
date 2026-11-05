# Step-by-Step Operations and Deployment Manual — Stratum-Laravel
### Stratum Sovereign Multi-Tenant Architecture — Isolation-by-Design Tooling Suite

> **"Isolation by design, not by discipline."**
>
> *Stratum is a reference architecture and tooling suite engineered to operate multiple tenant organizations over shared physical infrastructure with strict cryptographic and network isolation per organization, orchestrated through a command-line control plane. It is architected to minimize reliance on operational discipline to maintain tenant boundaries, and is provided on an "as-is" basis.*

**Workload Component:** Web Application Workload (PHP 8.4 / Laravel 11/12+ — Tier 3)  
**Revision:** 2.2.0  
**License:** Apache License, Version 2.0 (Apache-2.0)  
**Ownership:** Sandra Gabriela Puerto Torres / Isora Cloud Group  
**Contact & Support:** `contact@isora.com.co` | [https://stratum.isora.com.co](https://stratum.isora.com.co)

---

## 📋 Table of Contents
1. [Introduction and Architectural Role](#1-introduction-and-architectural-role)
2. [Prerequisites and System Requirements](#2-prerequisites-and-system-requirements)
3. [Step 1: Provisioning the Relational Database](#3-step-1-provisioning-the-relational-database)
4. [Step 2: Environment Configuration (.env)](#4-step-2-environment-configuration-env)
5. [Step 3: Cryptographic Key Generation (APP_KEY)](#5-step-3-cryptographic-key-generation-app_key)
6. [Step 4: Stack Startup and Dual Operational Modes](#6-step-4-stack-startup-and-dual-operational-modes)
7. [Step 5: Database Migrations and Seeding](#7-step-5-database-migrations-and-seeding)
8. [Step 6: Ingress Routing Registration](#8-step-6-ingress-routing-registration)
9. [Step 7: Verification and Health Probing](#9-step-7-verification-and-health-probing)
10. [Asynchronous Queue Workers and Operations](#10-asynchronous-queue-workers-and-operations)
11. [Troubleshooting Guide](#11-troubleshooting-guide)

---

## 1. Introduction and Architectural Role

`stratum-laravel` implements the **Tier 3 Consumer Workload** pattern specifically hardened for sovereign multi-tenant enterprise environments:

```mermaid
flowchart TD
    subgraph Host ["Stratum Host Infrastructure"]
        subgraph DMZ ["Platform DMZ Network (stratum_dmz)"]
            CoreDB["PostgreSQL 16 Engine<br/>(stratum-core)"]
        end

        subgraph OrgIsland ["Tenant Island: stratum_${TENANT_ORG}_internal"]
            Router["Boundary Router & L4 Proxy<br/>(stratum-org)"]
            
            subgraph Workload ["Laravel Workload Cluster"]
                App["Laravel Web App :80<br/>(PHP 8.4-FPM + Nginx)"]
                Worker["Queue Worker<br/>(Artisan CLI)"]
                Redis["Sovereign Redis 7 :6379<br/>(Cache, Sessions, Queues)"]
            end
        end
    end

    Router -->|"L7 HTTP Ingress"| App
    App -->|"TCP :6379 In-Memory Cache"| Redis
    Worker -->|"TCP :6379 Queue Jobs"| Redis
    App -->|"TCP :5432 L4 Egress"| Router
    Worker -->|"TCP :5432 L4 Egress"| Router
    Router -->|"L4 Stream Proxy"| CoreDB
```

### Security & Isolation Invariants
- **Zero Host Exposure:** No ports are published to host network interfaces (`0.0.0.0` or `127.0.0.1`). All ingress is terminated by `stratum-org`.
- **Topological Confinement:** Attached exclusively to the tenant private network (`stratum_${TENANT_ORG}_internal`), with zero direct routes to `stratum_dmz`.
- **Sovereign In-Memory State:** Dedicated local Redis instance guarantees that sessions, cache, and queues never co-mingle across tenants.
- **Rootless Execution:** Container executes with UID `1000` (`www-data`), all Linux capabilities dropped (`cap_drop: [ALL]`), and read-only scratch space where appropriate.

---

## 2. Prerequisites and System Requirements

Before deploying this workload, ensure the following components are operational:

1. **Stratum-Core Platform:** Relational database services (PostgreSQL 16) and `stratum_dmz` must be active.
2. **Tenant Island Gateway (`stratum-org`):** The network `stratum_${TENANT_ORG}_internal` must exist, and the boundary Nginx router must be running.
   ```bash
   # Verify the tenant internal network exists (e.g., for org 'acme')
   docker network ls --filter "name=stratum_acme_internal"
   ```
3. **Stratum-CLI:** Installed on the host for deterministic database and route provisioning.

### System Capacity Guidelines
| Metric | Minimum Requirement | Production Recommendation |
|---|---|---|
| **CPU Architecture** | x86_64 / arm64 | Multi-core x86_64 or Apple Silicon / Graviton |
| **RAM Quota** | 1 GB | 2 GB per active tenant |
| **Docker Engine** | 24.0+ (Compose v2.20+) | Latest stable engine release |
| **Storage Allocation** | 5 GB SSD | NVMe backed persistent volume storage |

---

## 3. Step 1: Provisioning the Relational Database

Provision an isolated database instance using `stratum-cli`:

```bash
stratum db create <TENANT_ORG> laravel --engine postgres
```

**Example for tenant `acme`:**
```bash
stratum db create acme laravel --engine postgres
```

The CLI outputs the generated database name (e.g., `acme_laravel`), the tenant user, and a cryptographically secure password. **Save these credentials for the next step.**

---

## 4. Step 2: Environment Configuration (.env)

Copy the environment template within the repository:

```bash
cp .env.example .env
chmod 600 .env
```

Edit `.env` to configure your tenant parameters:

```ini
# Tenant Identity (must match stratum-org island)
TENANT_ORG=acme
TZ=UTC

# Application Settings
APP_NAME="Laravel on Stratum"
APP_ENV=production
APP_DEBUG=false
APP_URL=https://app.acme.example.com

# Cryptographic Master Key (generated in Step 3)
APP_KEY=base64:yourGeneratedKeyHere...

# Database Connection (via Split-Horizon L4 Egress Proxy)
DB_CONNECTION=pgsql
DB_HOST=stratum-database-nginx
DB_PORT=5432
DB_DATABASE=acme_laravel
DB_USERNAME=acme_user
DB_PASSWORD=yourStrongDatabasePasswordHere

# Sovereign In-Memory Engine (Tenant-Dedicated Redis)
REDIS_CLIENT=phpredis
REDIS_HOST=redis
REDIS_PORT=6379
REDIS_PASSWORD=yourStrongRedisPasswordHere

CACHE_STORE=redis
QUEUE_CONNECTION=redis
SESSION_DRIVER=redis
SESSION_LIFETIME=120
```

---

## 5. Step 3: Cryptographic Key Generation (APP_KEY)

If you need to generate a new cryptographic key for `APP_KEY`, use PHP CLI in an ephemeral container:

```bash
APP_KEY=$(docker run --rm php:8.4-cli-alpine php -r "echo 'base64:'.base64_encode(random_bytes(32));")
echo "Generated APP_KEY: $APP_KEY"

# Inject into .env
sed -i "s|^APP_KEY=.*|APP_KEY=$APP_KEY|" .env
```

Verify that `.env` has the key populated:
```bash
grep "^APP_KEY=" .env
```

---

## 6. Step 4: Stack Startup and Dual Operational Modes

### Mode A: Production Sovereign Mode (Recommended)
In production, the application connects to the `stratum-org` boundary router and `stratum-core` PostgreSQL:

```bash
docker compose up -d --build
```

### Mode B: Standalone / Local Staging Mode (`--profile standalone`)
For local development or testing without the full Stratum infrastructure:
1. Temporarily uncomment the local port binding in `docker-compose.yml` (`"${LARAVEL_HOST_PORT:-8000}:80"`).
2. Boot with the `standalone` profile, which automatically provisions dedicated local PostgreSQL 16 and Redis 7 containers:
```bash
docker compose --profile standalone up -d --build
```

### Service Health Inspection
```bash
docker compose ps
```
Both `app` and `redis` should report `Up (healthy)`.

---

## 7. Step 5: Database Migrations and Seeding

Once the database and container are healthy, run the migrations:

```bash
docker compose exec app php artisan migrate --force
```

*(Optional)* Run database seeders if provided by your application:
```bash
docker compose exec app php artisan db:seed --force
```

---

## 8. Step 6: Ingress Routing Registration

To expose the Laravel application securely through Cloudflare Tunnel or the host gateway, register the route in `stratum-org`:

### Option A: Via `stratum-cli` (Recommended)
```bash
stratum route add acme laravel stratum-app-acme-laravel:80 --domain app.acme.example.com
```

### Option B: Manual Virtual Host Configuration
Add `/path/to/stratum-org/nginx/conf.d/laravel.conf`:

```nginx
server {
    listen 80;
    server_name app.acme.example.com;

    client_max_body_size 64M;

    location / {
        proxy_pass http://stratum-app-acme-laravel:80;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_connect_timeout 60s;
        proxy_read_timeout 300s;
    }
}
```

Reload the boundary router:
```bash
docker exec stratum-org-acme-nginx nginx -s reload
```

---

## 9. Step 7: Verification and Health Probing

Execute validation commands to confirm stack integrity:

### Test Redis Connectivity
```bash
docker compose exec app php artisan tinker --execute="Redis::ping();"
# Expected response: "+PONG" or "PONG"
```

### Test Database Connectivity
```bash
docker compose exec app php artisan db:show
```

### Test HTTP Health Probe
```bash
docker compose exec app curl -f -s http://127.0.0.1:80/up
# Expected response: {"status":"UP","tenant":"acme",...}
```

---

## 10. Asynchronous Queue Workers and Operations

### Production Performance Optimization
After code updates, clear and re-warm Laravel caches:
```bash
docker compose exec app php artisan optimize:clear
docker compose exec app php artisan config:cache
docker compose exec app php artisan route:cache
docker compose exec app php artisan view:cache
```

### Starting the Dedicated Queue Worker
To run background asynchronous tasks with Redis:
```bash
docker compose --profile worker up -d
```
Or start all services combined:
```bash
docker compose --profile all up -d
```

---

## 11. Troubleshooting Guide

| Symptom | Probable Cause | Corrective Procedure |
|---|---|---|
| `Connection refused: stratum-database-nginx:5432` | Tenant network disconnection or missing L4 stream proxy | Verify network attachment with `docker network inspect stratum_${TENANT_ORG}_internal` and ensure `stratum-org` Nginx has stream proxy enabled. |
| `No application encryption key has been specified` | `APP_KEY` missing in `.env` | Generate a 32-byte key via Step 3 and restart the container (`docker compose up -d`). |
| `Permission denied in storage/ or bootstrap/cache/` | Incorrect filesystem ownership | Run `docker compose exec app chown -R www-data:www-data /var/www/html/storage /var/www/html/bootstrap/cache` and `chmod -R 775 /var/www/html/storage`. |
| Container healthcheck fails with exit code 22 | Entrypoint or web server failure | Inspect logs with `docker compose logs app` and verify `public/index.php` is accessible. |
| `Redis server went away` | Wrong password or exhausted Redis memory | Check `REDIS_PASSWORD` in `.env` and verify memory limits in `docker-compose.yml`. |
