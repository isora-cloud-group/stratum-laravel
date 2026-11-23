# Third-Party Notices & Upstream Container Licenses — Stratum-Laravel

> **Informational Notice — Not Legal Advice:**  
> Stratum-Laravel (the container build definitions, Compose orchestration, entrypoint hardening scripts, and diagnostic entrypoint created by **Sandra Gabriela Puerto Torres (SGPT)** / **Isora Cloud Group**) is distributed under the **Apache License, Version 2.0 (Apache-2.0)**. When building and running `stratum-laravel`, operators pull and execute upstream third-party software images from their respective distributors under each project's own license terms.  
>  
> This inventory summarizes the declared upstream licenses for planning and transparency **without offering legal opinions**. Before offering any Stratum deployment as a hosted or commercial managed service to external third parties, review flagged items with qualified intellectual property counsel.

---

## 1. Upstream Container Images Used by `stratum-laravel`

| Image / Project | Role in `stratum-laravel` | Upstream License | Commercial & Redistribution Notes |
|---|---|---|---|
| **`serversideup/php:8.4-fpm-nginx-alpine`** | Runtime container base (PHP-FPM 8.4 + Nginx + s6-overlay on Alpine) | **GPL-3.0-or-later** *(upstream image scripts/definitions)* + **PHP License 3.01** + Alpine/Nginx components | Review GPL-3.0 obligations if redistributing pre-built derivative container images publicly rather than building locally from upstream sources. |
| **`composer:2.8`** | Multi-stage build dependency resolver (build stage only) | **MIT** | Build-time stage only; not included in the final runtime image. |
| **`node:22-alpine`** | Multi-stage build frontend/Vite asset compiler (build stage only) | **MIT** (Node.js) | Build-time stage only; not included in the final runtime image. |
| **`valkey/valkey:8.1-alpine`** | Dedicated/isolated sovereign in-memory cache, sessions & queue broker (`isolated` / `test`) | **BSD-3-Clause** (Linux Foundation) | Permissive OSI license. Replaces source-available Redis >= 7.4 (RSALv2 / SSPLv1 / AGPLv3). Retain upstream copyright and BSD-3-Clause notices. |
| **`postgres:16-alpine`** | Dedicated/isolated relational persistence engine (`isolated` / `test`) | **PostgreSQL License** (Permissive, MIT/BSD-style) | Permissive OSI license. Retain upstream copyright notice. |

For full upstream license alignment across Tier 1 (`stratum-core`) and Tier 2 (`stratum-org`), including **MongoDB Server (SSPL v1)** and peer Tier 3 workloads, consult `stratum-core/THIRD-PARTY-NOTICES.md`.

---

## 2. Nominative Trademark Fair Use Notice

All product names and trademarks referenced in this repository — including **Laravel®** (Taylor Otwell), **PHP®**, **Docker®**, **Nginx®**, **PostgreSQL®**, **Valkey™**, and **Redis®** — remain the property of their respective trademark owners. References to **Redis®** (such as `REDIS_CLIENT=phpredis`, `REDIS_HOST`/`REDIS_PORT`/`REDIS_USERNAME`/`REDIS_PASSWORD`/`REDIS_PREFIX`, `REDISCLI_AUTH`, or network alias `redis`) are used **strictly in a nominative, descriptive sense** to identify wire-protocol compatibility (RESP2/RESP3) for Laravel and `phpredis` drivers connecting to **Valkey 8.1**, and do not imply endorsement, sponsorship, or affiliation.
