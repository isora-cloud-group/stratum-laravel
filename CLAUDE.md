# CLAUDE.md — Stratum-Laravel Guidelines & Architecture Directives

> **«Aislamiento por diseño, no por disciplina»** — *(“Isolation by design, not by discipline”)*

## Repository Overview
`stratum-laravel` provides a production-grade, hardened containerized boilerplate for **PHP 8.4 / Laravel 11/12+** applications designed to execute as a pure **Tier 3 Consumer Workload** inside the **Stratum Sovereign Multi-Tenant Architecture**.

## Architectural Constraints
1. **Network Placement:**
   - The application connects solely to the organization internal network (`stratum_${TENANT_ORG}_internal`).
   - Zero access to `stratum_dmz`. Ingress is handled strictly by the organization Nginx router.
2. **Persistence Connectivity:**
   - Relational database: Connects to `stratum-database-nginx:5432` (PostgreSQL) via split-horizon.
   - Cache, Sessions & Queues: Dedicated sovereign local Redis (`redis:6379`).
3. **Container Hardening:**
   - Linux capabilities stripped: `cap_drop: [ALL]`.
   - Privilege escalation blocked: `security_opt: [no-new-privileges:true]`.
   - Read-only container root filesystem where applicable, with `/tmp` on tmpfs.

## Validation & Maintenance Commands
```bash
# Validate Docker Compose syntax:
docker compose config

# Run database migrations:
docker compose exec app php artisan migrate --force

# Optimize Laravel cache for production:
docker compose exec app php artisan optimize
```

## Attribution & Legal
- **Author & Copyright:** Sandra Gabriela Puerto Torres / Isora Cloud Group
- **License:** Apache License, Version 2.0 (Apache-2.0)
- **Version:** 2.1.0
