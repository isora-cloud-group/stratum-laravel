# Contributing to Stratum-Laravel

Thank you for contributing to the `stratum-laravel` enterprise workload template!

## Philosophy & Core Principles
This project strictly adheres to the **Stratum Consumer Pattern (Tier 3)**, meaning any architectural changes must follow these invariants:
1. **Zero Public Ports Policy:** Production modes (`delegated`, `isolated`) never publish host ports. Only `--profile test` binds `127.0.0.1:${APP_LOCAL_PORT:-8000}:80` for local development and CI.
2. **Three Exclusive Modes:** Every service in `docker-compose.yml` and `docker-compose.outbound.yml` must declare explicit `profiles:` (`delegated`, `isolated`, `test`, `delegated-worker`, `isolated-worker`, `test-worker`).
3. **Persistence Boundary & Sovereign State:** In `delegated` mode, relational persistence connects through `nginx-org-boundary` to central PostgreSQL (`stratum-database-nginx:5432`) and cache/queues connect to Org Valkey (`valkey:6379`) with prefix-scoped ACLs (`<org>_<app>`). In `isolated` and `test` modes, dedicated PostgreSQL 16 and Valkey 8.1 run exclusively on private `app_internal` (`internal: true`).
4. **1:1 Env Parity & Hardening:** Every `${VAR}` referenced in Compose must exist in `.env.example` and vice versa. Enforce `read_only: true`, `cap_drop: [ALL]`, `no-new-privileges:true`, and pinned image tags (zero `:latest`).
5. **English Language Standard:** All code comments, documentation, commit messages, and manifests must be written in clear technical English.

## Submitting Pull Requests
1. Fork the repository and create a branch from `main`.
2. Ensure all validation checks pass:
   ```bash
   for m in delegated isolated test; do
     docker compose --env-file .env.example --profile "$m" --profile "${m}-worker" config --quiet
   done
   docker compose -f docker-compose.yml -f docker-compose.outbound.yml --env-file .env.example --profile delegated config --quiet
   php -l public/index.php
   bash -n scripts/harden-security.sh
   ```
3. Open a Pull Request against the `main` branch.
