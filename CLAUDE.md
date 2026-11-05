# CLAUDE.md — Stratum-Laravel Guidelines & Architecture Directives

> **"Isolation by design, not by discipline."**

## Repository Overview
`stratum-laravel` provides a production-grade, hardened containerized boilerplate for **PHP 8.4 / Laravel 11/12+** applications designed to execute as a pure **Tier 3 Consumer Workload** inside the **Stratum Sovereign Multi-Tenant Architecture**.

## Architectural Constraints
1. **Network Placement:**
   - The application connects solely to the organization internal network (`stratum_${TENANT_ORG}_internal`).
   - Zero access to `stratum_dmz`. Ingress is handled strictly by the organization Nginx router.
2. **Dual Operational Modes:**
   - Production Mode: Connects to `stratum-database-nginx:5432` (PostgreSQL) and sovereign Redis inside the island.
   - Standalone Mode (`--profile standalone`): Launches local PostgreSQL 16 and Redis 7 for local development and CI testing.
   - Worker Mode (`--profile worker`): Launches decoupled asynchronous queue worker.
3. **Container Hardening:**
   - Linux capabilities stripped: `cap_drop: [ALL]`.
   - Privilege escalation blocked: `security_opt: [no-new-privileges:true]`.
   - Scratch storage on in-memory tmpfs: `/tmp:size=256m`.
   - Unprivileged user execution: `USER www-data`.
4. **Zero Host Ports Policy:**
   - No host ports are bound in production (`0.0.0.0` or `127.0.0.1` unbound).

## Validation & Maintenance Commands
```bash
# Validate Docker Compose syntax:
docker compose config

# Validate with profiles:
docker compose --profile standalone config
docker compose --profile all config

# Run database migrations:
docker compose exec app php artisan migrate --force

# Optimize Laravel cache for production:
docker compose exec app php artisan optimize
```

## Attribution & Legal
- **Author & Copyright:** Sandra Gabriela Puerto Torres / Isora Cloud Group
- **License:** Apache License, Version 2.0 (Apache-2.0)
- **Version:** 2.2.0
