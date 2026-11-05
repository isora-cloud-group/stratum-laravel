# ==============================================================================
# STRATUM-LARAVEL — Agnostic Workload Container Builder
# Hardened for Stratum Sovereign Multi-Tenant Architecture
# ==============================================================================
# The application source code is provided by the development repository / CI/CD.
# Stratum provides the container hardening, network isolation, and runtime environment.

ARG PHP_VERSION=8.4
ARG COMPOSER_VERSION=latest
ARG NODE_VERSION=lts-alpine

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
RUN if [ -f package.json ]; then \
        npm install --ignore-scripts && (npm run build 2>/dev/null || true); \
    else \
        mkdir -p public/build; \
    fi

# ------------------------------------------------------------------------------
# STAGE 3: Production Hardened Runtime (PHP-FPM + Nginx)
# ------------------------------------------------------------------------------
FROM serversideup/php:${PHP_VERSION}-fpm-nginx-alpine

# Set Laravel-specific environment variables and security hardening
ENV PHP_OPCACHE_ENABLE=1 \
    PHP_DISPLAY_ERRORS=0 \
    WEB_DOCUMENT_ROOT=/var/www/html/public \
    # Mitigate early-execution and argument injection attacks
    PHP_CGI_FIX_PATHINFO=0 \
    PHP_EXPOSE_PHP=0 \
    PHP_ALLOW_URL_INCLUDE=0 \
    TZ=UTC

USER root

# Install security and diagnostic utilities
RUN apk add --no-cache curl procps tini 2>/dev/null || true

# Optional Security Hardening hook (triggered if ENABLE_SECURITY_HARDENING=true)
COPY scripts/harden-security.sh /etc/entrypoint.d/99-harden-security.sh
RUN chmod +x /etc/entrypoint.d/99-harden-security.sh 2>/dev/null || true

# Copy application source code provided by user or CI/CD
COPY . /var/www/html

# Copy vendor and built assets if produced in previous stages
COPY --from=vendor /app/vendor/ /var/www/html/vendor/
COPY --from=assets /app/public/build/ /var/www/html/public/build/

# Ensure proper permissions for runtime storage and cache
RUN mkdir -p /var/www/html/storage/framework/cache \
             /var/www/html/storage/framework/sessions \
             /var/www/html/storage/framework/views \
             /var/www/html/storage/logs \
             /var/www/html/bootstrap/cache \
             /var/www/html/public \
    && chown -R www-data:www-data /var/www/html/storage /var/www/html/bootstrap/cache /var/www/html/public \
    && chmod -R 775 /var/www/html/storage /var/www/html/bootstrap/cache

USER www-data
