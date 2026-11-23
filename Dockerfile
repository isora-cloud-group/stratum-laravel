# ==============================================================================
# STRATUM-LARAVEL — Agnostic Workload Container Builder
# Hardened for Stratum Sovereign Multi-Tenant Architecture (v3.1.0)
# ==============================================================================
# The application source code is provided by the development repository / CI/CD.
# Stratum provides container hardening, read-only rootfs prep, and runtime env.

ARG PHP_VERSION=8.4
ARG COMPOSER_VERSION=2.8
ARG NODE_VERSION=22-alpine

# ------------------------------------------------------------------------------
# STAGE 1: Composer Dependencies (Conditional on developer codebase)
# ------------------------------------------------------------------------------
FROM composer:${COMPOSER_VERSION} AS vendor
WORKDIR /app
COPY . .
RUN if [ -f composer.json ]; then \
        composer install --no-dev --ignore-platform-reqs --no-interaction --no-scripts --prefer-dist; \
    else \
        mkdir -p vendor; \
    fi

# ------------------------------------------------------------------------------
# STAGE 2: Node.js / Vite Asset Compilation (Conditional on developer codebase)
# ------------------------------------------------------------------------------
FROM node:${NODE_VERSION} AS assets
WORKDIR /app
COPY . .
RUN if [ -f package-lock.json ]; then \
        npm ci --ignore-scripts && (npm run build || true); \
    elif [ -f package.json ]; then \
        npm install --ignore-scripts && (npm run build || true); \
    else \
        mkdir -p public/build; \
    fi

# ------------------------------------------------------------------------------
# STAGE 3: Production Hardened Runtime (PHP-FPM + Nginx, Unprivileged www-data)
# ------------------------------------------------------------------------------
FROM serversideup/php:${PHP_VERSION}-fpm-nginx-alpine

ARG APP_PORT=80

# Set Laravel-specific environment variables, read-only runtime defaults, and hardening
ENV PHP_OPCACHE_ENABLE=1 \
    PHP_DISPLAY_ERRORS=0 \
    WEB_DOCUMENT_ROOT=/var/www/html/public \
    NGINX_WEBROOT=/var/www/html/public \
    NGINX_HTTP_PORT=${APP_PORT} \
    NGINX_LISTEN_IP_PROTOCOL=ipv4 \
    SSL_MODE=off \
    LOG_OUTPUT_LEVEL=warn \
    PHP_CGI_FIX_PATHINFO=0 \
    PHP_EXPOSE_PHP=0 \
    PHP_ALLOW_URL_INCLUDE=0 \
    PHP_INI_SCAN_DIR="/usr/local/etc/php/conf.d:/tmp/stratum-php.d" \
    TZ=UTC

USER root

# Optional Security Hardening hook (writes to /tmp/stratum-php.d under read_only: true)
COPY scripts/harden-security.sh /etc/entrypoint.d/99-harden-security.sh
RUN chmod +x /etc/entrypoint.d/99-harden-security.sh

# Copy application source code provided by developer repository or CI/CD
COPY --chown=www-data:www-data . /var/www/html

# Copy vendor and built assets produced in build stages
COPY --chown=www-data:www-data --from=vendor /app/vendor/ /var/www/html/vendor/
COPY --chown=www-data:www-data --from=assets /app/public/build/ /var/www/html/public/build/

# Prepare storage/cache layout compatible with read_only: true, tmpfs, and volumes
RUN rm -rf /var/www/html/scripts \
    && mkdir -p /var/www/html/storage/app/public \
                /var/www/html/storage/framework/cache \
                /var/www/html/storage/framework/sessions \
                /var/www/html/storage/framework/views \
                /var/www/html/storage/logs \
                /var/www/html/bootstrap/cache \
                /var/www/html/public \
    && chown -R www-data:www-data /var/www/html/storage /var/www/html/bootstrap/cache /var/www/html/public \
    && chmod -R 775 /var/www/html/storage /var/www/html/bootstrap/cache

USER www-data

# Pre-render Nginx configs at build time so read_only: true rootfs boots cleanly
RUN S6_INITIALIZED=true /etc/entrypoint.d/10-init-webserver-config.sh

# Prevent runtime entrypoint scripts from attempting writes to read-only /etc/nginx
ENV DISABLE_DEFAULT_CONFIG=true

HEALTHCHECK --interval=30s --timeout=5s --start-period=15s --retries=3 \
    CMD curl -fsS "http://127.0.0.1:${NGINX_HTTP_PORT:-80}/up" >/dev/null || exit 1
