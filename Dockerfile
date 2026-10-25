# ==============================================================================
# MULTI-STAGE LARAVEL BUILDER
# Includes Composer & Node.js (Vite) out-of-the-box
# ==============================================================================

# ------------------------------------------------------------------------------
# STAGE 1: Composer Dependencies
# ------------------------------------------------------------------------------
FROM composer:2.7 AS vendor
WORKDIR /app
# Copy composer files first for caching
COPY composer.json composer.lock* ./
RUN composer install \
    --no-dev \
    --ignore-platform-reqs \
    --no-interaction \
    --no-scripts \
    --prefer-dist

# ------------------------------------------------------------------------------
# STAGE 2: Node.js / Vite Asset Compilation
# ------------------------------------------------------------------------------
FROM node:20-alpine AS assets
WORKDIR /app
# Copy node config and vendor (for plugins)
COPY package.json package-lock.json* vite.config.js ./
RUN npm ci

# Copy application source for asset compilation
COPY resources/ resources/
COPY public/ public/
# Compile assets
RUN npm run build

# ------------------------------------------------------------------------------
# STAGE 3: Production Runtime (PHP 8.4 + Nginx)
# ------------------------------------------------------------------------------
# Using ServerSideUp's optimized PHP-FPM + Nginx image (Ready for Laravel 12/13)
FROM serversideup/php:8.4-fpm-nginx-alpine

# Set Laravel-specific environment variables for the container
ENV PHP_OPCACHE_ENABLE=1 \
    PHP_DISPLAY_ERRORS=0 \
    WEB_DOCUMENT_ROOT=/var/www/html/public

USER root

# Copy application source code
COPY . /var/www/html

# Copy vendor and built assets from previous stages
COPY --from=vendor /app/vendor/ /var/www/html/vendor/
COPY --from=assets /app/public/build/ /var/www/html/public/build/

# Ensure proper permissions (s6-overlay standard in serversideup)
RUN mkdir -p /var/www/html/storage /var/www/html/bootstrap/cache \
    && chown -R www-data:www-data /var/www/html/storage /var/www/html/bootstrap/cache \
    && chmod -R 775 /var/www/html/storage /var/www/html/bootstrap/cache

USER www-data

# The container entrypoint automatically handles migrations if you want:
# ENV AUTORUN_LARAVEL_MIGRATION=true
