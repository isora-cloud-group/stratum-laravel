# CLAUDE.md — Stratum-Laravel Guidelines & Architecture Directives

> **"Isolation by design, not by discipline."**

## Repository Overview
`stratum-laravel` provides a hardened, production-ready containerized workload template for **PHP 8.4 / Laravel 11/12+** inside the **Stratum Sovereign Multi-Tenant Architecture** (`v3.1.0`), supporting all **three exclusive deployment modes** (`delegated`, `isolated`, `test`), mode-scoped workers (`delegated-worker`, `isolated-worker`, `test-worker`), and optional web-only `outbound` internet override (`docker-compose.outbound.yml`).

## Architectural Constraints (Strict Invariants)
1. **Explicit Compose Profiles (Zero Unprofiled Services):**
   - Every service MUST declare an explicit `profiles:` list (`delegated`, `isolated`, `test`, `delegated-worker`, `isolated-worker`, `test-worker`). Never combine conflicting exclusive modes concurrently, and never reintroduce retired legacy profiles (`multi-org*`, `unique-org*`, `standalone`, `all`).
   - Services in `docker-compose.outbound.yml` (`app-delegated`, `app-isolated`) MUST also carry matching explicit `profiles:` lists.
   - Shared internal engine/worker services (`worker-dedicated`, `postgres`, `valkey`) must NOT carry a static `stratum.mode` label or a `-isolated`/`-test` suffix so `stratum doctor` can accurately distinguish active `isolated` vs `test` modes.
2. **Linux Kernel Network Namespace Confinement:**
   - Never declare `internal: true` on external networks (`tenant_network`, `stratum_outbound`).
   - Never attach any `stratum-laravel` service to `stratum_dmz`, `stratum_tunnel`, `stratum_database_internal`, or any gateway bay (`stratum_<org>_ingress`).
   - `app-delegated` and `worker-delegated` attach solely to `tenant_network` (`stratum_${TENANT_ORG:-tenant}_internal`) and consume central PostgreSQL (`stratum-database-nginx:5432` via `nginx-org-boundary`) and Org Valkey (`valkey:6379`).
   - `app-isolated` attaches to `tenant_network` (for HTTP ingress from `nginx-org-boundary`) + `app_internal` (`internal: true`, `enable_ipv6: false`).
   - `app-test` attaches solely to `app_internal` + `test_local` (`enable_icc: false`), binding `127.0.0.1:${APP_LOCAL_PORT:-8000}:80`.
   - Dedicated `postgres`, `valkey`, and `worker-dedicated` attach **exclusively** to `app_internal`.
   - Optional runtime web egress (`stratum_outbound`) uses `docker-compose.outbound.yml` on `delegated`/`isolated` web containers only and NEVER attaches `postgres`, `valkey`, workers, or `test` mode.
3. **1:1 Env Contract & Valkey 8.1 ACL:**
   - Every `${VAR}` interpolated in `docker-compose.yml` or `docker-compose.outbound.yml` MUST exist in `.env.example`, and vice versa (verified by `stratum-core/tests/validate_specs.py` — zero `:latest` tags).
   - `public/index.php` and Compose map uniform `CACHE_HOST`, `CACHE_PORT`, `CACHE_USER`, `CACHE_PASSWORD`, `CACHE_PREFIX` cleanly to Laravel/phpredis nominative `REDIS_*` variables (`REDIS_CLIENT=phpredis`, `$client->auth([$user, $pass])`, `Redis::OPT_PREFIX`).
   - Dedicated Valkey 8.1 (`valkey/valkey:8.1-alpine`, BSD-3-Clause, `user: "999:1000"`, `read_only: true`, `--aclfile /tmp/users.acl`) enforces `user default off`, `user healthcheck on >$VALKEY_HEALTHCHECK_PASSWORD -@all +ping` (strict left-to-right rule order), and prefix-scoped app ACL user (`~${CACHE_PREFIX}* &${CACHE_PREFIX}* -@dangerous -acl -config -module -debug -shutdown -flushall -flushdb -save -bgsave -bgrewriteaof -replicaof -slaveof -keys`). Drain all queues before migrating from legacy Redis.
4. **Container Hardening & Read-Only Rootfs:**
   - All services enforce `read_only: true`, `cap_drop: [ALL]`, `no-new-privileges:true`, bounded `tmpfs` mounts (`/tmp`, `/run` with `exec` for `s6-overlay`, `/var/cache/nginx`, `/var/log/nginx`, `/var/www/html/bootstrap/cache`), plus persistent `laravel_storage` volume.
   - `www-data` (`UID 82`) runs rootless; `scripts/harden-security.sh` writes `/tmp/stratum-php.d/99-stratum-security.ini` via `PHP_INI_SCAN_DIR` when `ENABLE_SECURITY_HARDENING=true`. Keep `scripts/harden-security.sh` executable (`100755`) and covered by CI runtime assertion on `disable_functions`.
5. **Zero Public Ports & Shared Responsibility:**
   - `0.0.0.0` / `::` port bindings are prohibited. Only `app-test` binds `127.0.0.1:${APP_LOCAL_PORT:-8000}:80`.
   - Describe isolation accurately as Linux kernel network namespaces + `DOCKER-USER` (never "physical isolation"), and document Shared Responsibility within `stratum_${TENANT_ORG}_internal`.

## Validation Commands
```bash
# Validate all 3 modes + worker profiles + outbound override:
for m in delegated isolated test; do
  docker compose --env-file .env.example --profile "$m" --profile "${m}-worker" config --quiet
done
docker compose -f docker-compose.yml -f docker-compose.outbound.yml --env-file .env.example --profile delegated config --quiet
docker compose -f docker-compose.yml -f docker-compose.outbound.yml --env-file .env.example --profile isolated config --quiet

# Lint PHP entrypoint & shell hardening hook:
php -l public/index.php && bash -n scripts/harden-security.sh
```

## Attribution & Legal
- **Architect, Designer & Project Owner:** Sandra Gabriela Puerto Torres (SGPT) / Isora Cloud Group *(architect and designer; not the code creator)*
- **Code Generation & AI Engineering:** Google Antigravity AI · DeepSeek *(initial v1 code generation)*
- **License:** Apache License, Version 2.0 (Apache-2.0) — see `THIRD-PARTY-NOTICES.md`
- **Version:** 3.1.0
