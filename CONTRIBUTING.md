# Contributing to Stratum-Laravel

Thank you for contributing to the `stratum-laravel` enterprise boilerplate! 

## Philosophy & Core Principles
This project strictly adheres to the **Stratum Consumer Pattern (Tier 3)**, meaning any architectural changes must follow these invariants:
1. **Zero Host Ports Policy:** No exposed ports (`ports: []`) in production Docker Compose manifests.
2. **Persistence Boundary & Sovereign State:** In production, relational persistence (PostgreSQL) connects through the organization boundary proxy (`stratum-database-nginx`). A dedicated, sovereign in-memory cache (`redis`) is hosted inside `stratum_${TENANT_ORG}_internal` for isolated session state, cache, and queues (strictly conforming to Stratum ADR-0003).
3. **Standalone Parity:** The repository must maintain complete standalone emulation capability (`--profile standalone`) with local PostgreSQL 16 and Redis 7 for automated CI smoke testing and local developer workflows.
4. **Multi-Stage Builds:** The runtime container must remain lightweight (PHP-FPM + Nginx only). Node.js and Composer run strictly in ephemeral multi-stage build layers.
5. **English Language Standard:** All code comments, documentation, commit messages, and manifests must be written 100% in professional technical English.

## Submitting Pull Requests
1. Fork the repository.
2. Create a feature branch: `git checkout -b feature/your-feature-name`.
3. Ensure your `Dockerfile` changes are optimized and your `docker-compose.yml` adheres to security constraints (`no-new-privileges`, `cap_drop: [ALL]`, resource limits).
4. Run validation checks:
   ```bash
   docker compose config
   docker compose --profile standalone config
   docker compose --profile all config
   ```
5. Open a Pull Request against the `main` branch.
