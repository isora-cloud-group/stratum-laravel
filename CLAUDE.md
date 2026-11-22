# CLAUDE.md — Stratum-Laravel Guidelines & Architecture Directives

> **"Isolation by design, not by discipline."**

## Repository Overview
`stratum-laravel` provides a hardened, production-ready containerized workload template for **PHP 8.4 / Laravel 11/12+** inside the **Stratum Sovereign Multi-Tenant Architecture** (`v3.0.0`), supporting all **five explicit deployment scenarios** (`multi-org`, `multi-org-dedicated`, `unique-org`, `unique-org-dedicated`, `standalone`).

## Architectural Constraints (Strict Invariants)
1. **Explicit Compose Profiles (Zero Unprofiled Services):**
   - Every service MUST declare an explicit `profiles:` list (`multi-org`, `multi-org-dedicated`, `unique-org`, `unique-org-dedicated`, `standalone`, and explicit `*-worker` profiles). Legacy profile `all` is forbidden.
2. **Linux Kernel Network Namespace Confinement:**
   - Never declare `internal: true` on external networks (`tenant_network`, `stratum_applications`, `stratum_outbound`).
   - Never attach any `stratum-laravel` service to `stratum_dmz`, `stratum_egress`, or `stratum_gateway_internal`.
   - `app-unique-org` and `app-unique-org-dedicated` attach to `stratum_applications` with alias `app-${APP_PROJECT:-laravel}` (`:80`) for `stratum-apps-gatekeeper`.
   - Dedicated `postgres`, `valkey`, and `worker-dedicated` attach **exclusively** to `app_internal` (`internal: true`, `enable_ipv6: false`).
   - Optional runtime web egress (`stratum_outbound`) uses `docker-compose.outbound.yml` only and NEVER attaches DB/cache engines or workers.
3. **Uniform Env Contract & Valkey 8.1 ACL:**
   - `.env.example` follows the uniform Tier 3 contract (`APP_PROJECT`, `TENANT_ORG`, `APP_PORT=80`, `APP_LOCAL_PORT=8000`, `DB_NAME`, `DB_USER`, `CACHE_HOST`, `CACHE_PORT`, `CACHE_PASSWORD`, pinned image vars — zero `:latest`).
   - Dedicated cache uses `valkey/valkey:8.1-alpine` (BSD-3-Clause, `user: "999:1000"`, `read_only: true`, `--aclfile /tmp/users.acl`, `REDISCLI_AUTH` healthcheck). Drain all queues before migrating from legacy Redis. References to **Redis®** (`REDIS_*`, `phpredis`) are strictly nominative for RESP2/RESP3 compatibility.
4. **Container Hardening & Read-Only Rootfs:**
   - All services enforce `read_only: true`, `cap_drop: [ALL]`, `no-new-privileges:true`, and bounded `tmpfs` mounts (`/tmp`, `/run` with `exec` for `s6-overlay`, `/var/cache/nginx`, `/var/log/nginx`, `/var/www/html/bootstrap/cache`), plus `laravel_storage` volume.
   - `www-data` (`UID 82`) runs rootless; `scripts/harden-security.sh` writes `/tmp/stratum-php.d/99-stratum-security.ini` via `PHP_INI_SCAN_DIR`.
5. **Zero Public Ports & Shared Responsibility:**
   - `0.0.0.0` / `::` port bindings are prohibited. Only `app-standalone` publishes `127.0.0.1:${APP_LOCAL_PORT:-8080}:80`.
   - Describe isolation accurately as Linux kernel network namespaces + `DOCKER-USER` (never "physical isolation"), and document Shared Responsibility within shared `stratum_${TENANT_ORG}_internal` / `stratum_applications`.

## Validation Commands
```bash
# Validate all 5 scenario profiles:
for p in multi-org multi-org-dedicated unique-org unique-org-dedicated standalone; do
  docker compose --env-file .env.example --profile "$p" config --quiet
done

# Validate optional web-only outbound override:
docker compose -f docker-compose.yml -f docker-compose.outbound.yml --env-file .env.example --profile unique-org config --quiet

# Lint PHP entrypoint and hardening script:
php -l public/index.php && bash -n scripts/harden-security.sh
```

## Attribution & Legal
- **Author & Copyright:** Sandra Gabriela Puerto Torres (SGPT) / Isora Cloud Group
- **AI Engineering:** Google Antigravity AI · DeepSeek
- **License:** Apache License, Version 2.0 (Apache-2.0) — see `THIRD-PARTY-NOTICES.md`
- **Version:** 3.0.0
