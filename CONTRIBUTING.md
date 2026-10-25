# Contributing to Laravel Stratum

Thank you for considering contributing to the Laravel Stratum boilerplate! 

## Philosophy
This project strictly adheres to the **Stratum Consumer Pattern**, meaning any architectural changes must follow these rules:
1. **Zero Trust Integration:** No exposed ports (`ports: []`) in Docker Compose.
2. **Centralized Persistence:** Databases and Cache must always point to the Stratum Gateway (`stratum_dmz`). Local persistence containers (like `mysql` or `redis` services) are not allowed in this boilerplate.
3. **Multi-Stage Builds:** The final runtime container must remain as thin as possible (PHP-FPM + Nginx only). Node.js and Composer must run only in ephemeral build stages.

## Submitting Pull Requests
1. Fork the repository.
2. Create a feature branch: `git checkout -b feature/your-feature-name`.
3. Ensure your `Dockerfile` changes are optimized and your `docker-compose.yml` adheres to the security constraints (`no-new-privileges`, limits).
4. Open a Pull Request.
