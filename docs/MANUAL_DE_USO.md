# Manual de Operación y Despliegue Paso a Paso — Stratum-Laravel
### Stratum Sovereign Multi-Tenant Architecture — Isolation-by-Design Tooling Suite

> **«Aislamiento por diseño, no por disciplina»**  
> *(“Isolation by design, not by discipline”)*
>
> *Stratum es una arquitectura de referencia y un conjunto de herramientas para operar múltiples organizaciones (inquilinos) sobre una misma infraestructura, con aislamiento de red por organización y un plano de control administrativo en línea de comandos. Está diseñada para reducir la dependencia de la disciplina operativa en el aislamiento entre inquilinos, y no constituye garantía de resultado.*

**Componente:** Carga de Trabajo de Aplicación Web (PHP 8.4 / Laravel 11/12+ — Tier 3)  
**Versión:** 2.1.0  
**Licencia:** Apache License, Version 2.0 (Apache-2.0)  
**Titularidad:** Sandra Gabriela Puerto Torres / Isora Cloud Group  
**Contacto y Soporte:** `contact@isora.com.co` | [https://sandrapuerto.com](https://sandrapuerto.com)

---

## 📋 Tabla de Contenidos
1. [Introducción y Rol en la Arquitectura](#1-introducción-y-rol-en-la-arquitectura)
2. [Requisitos Previos Indispensables](#2-requisitos-previos-indispensables)
3. [Paso 1: Aprovisionar Base de Datos con Stratum-CLI](#3-paso-1-aprovisionar-base-de-datos-con-stratum-cli)
4. [Paso 2: Configuración del Archivo .env](#4-paso-2-configuración-del-archivo-env)
5. [Paso 3: Generación de la Clave Criptográfica (APP_KEY)](#5-paso-3-generación-de-la-clave-criptográfica-app_key)
6. [Paso 4: Construcción y Puesta en Marcha](#6-paso-4-construcción-y-puesta-en-marcha)
7. [Paso 5: Ejecución de Migraciones de Base de Datos](#7-paso-5-ejecución-de-migraciones-de-base-de-datos)
8. [Paso 6: Publicación de la Ruta en la Isla Organizacional](#8-paso-6-publicación-de-la-ruta-en-la-isla-organizacional)
9. [Paso 7: Verificación Integral del Despliegue](#9-paso-7-verificación-integral-del-despliegue)
10. [Operaciones, Colas y Mantenimiento](#10-operaciones-colas-y-mantenimiento)
11. [Resolución de Problemas Frecuentes (Troubleshooting)](#11-resolución-de-problemas-frecuentes-troubleshooting)

---

## 1. Introducción y Rol en la Arquitectura

`stratum-laravel` implementa el patrón de **Carga de Trabajo Consumidora (Tier 3)** optimizada para entornos multi-inquilino de alta seguridad:

```
                  [stratum-org Router (Nginx L7)]
                                 │
  ┌──────────────────────────────┴─────────────────────────────┐
  │ Red Interna: stratum_<org>_internal                        │
  │                                                            │
  │  ┌──────────────────────────┐    ┌──────────────────────┐  │
  │  │ stratum-app-<org>-laravel│    │ Redis Soberano       │  │
  │  │ (PHP 8.4-FPM + Nginx)    │◄──►│ (Sesiones / Caché)   │  │
  │  └─────────────┬────────────┘    └──────────────────────┘  │
  │                │                                           │
  │                ▼ Conecta a: stratum-database-nginx:5432    │
  │  [Enrutado vía Split-Horizon hacia PostgreSQL en DMZ]      │
  └────────────────────────────────────────────────────────────┘
```

### Características de Seguridad
- **Sin acceso directo a la DMZ:** El contenedor solo se comunica dentro de la red privada del inquilino (`stratum_${TENANT_ORG}_internal`).
- **Cero puertos de host expuestos:** Todo el tráfico entrante proviene exclusivamente del enrutador de frontera Nginx de la organización.
- **Soberanía de Datos:** Utiliza una instancia de Redis dedicada para caché, sesiones y colas, evitando la cohabitación de memoria con otros inquilinos.

---

## 2. Requisitos Previos Indispensables

Antes de iniciar el despliegue de Laravel, asegúrese de contar con:

1. **Stratum-Core en Ejecución:** Los servicios de persistencia (PostgreSQL) y la red DMZ deben estar activos.
2. **Isla Organizacional Activa:** La red `stratum_${TENANT_ORG}_internal` debe existir y su enrutador Nginx debe estar arriba.
   ```bash
   # Comprobar que la red del inquilino existe (ejemplo: org 'isora')
   docker network ls --filter "name=stratum_isora_internal"
   ```
3. **Stratum-CLI Instalado:** Para aprovisionar la base de datos de manera determinista y segura.

---

## 3. Paso 1: Aprovisionar Base de Datos con Stratum-CLI

Ejecute en la terminal del host el comando de aprovisionamiento:

```bash
stratum db create <TENANT_ORG> laravel --engine postgres
```

**Ejemplo para el inquilino `isora`:**
```bash
stratum db create isora laravel --engine postgres
```

El CLI generará la base de datos `isora_laravel`, el usuario `isora` con permisos mínimos y una contraseña de alta entropía. El comando imprimirá en pantalla las credenciales requeridas. **Guarde estos valores para el siguiente paso.**

---

## 4. Paso 2: Configuración del Archivo .env

Copie la plantilla de variables dentro del directorio del proyecto:

```bash
cp .env.example .env
nano .env
```

Complete las variables obligatorias:

```ini
# Identificador del Inquilino (debe coincidir con la isla stratum-org)
TENANT_ORG=acme
TZ=America/Bogota

# Configuración de Laravel
APP_NAME="Laravel Sovereign Workload"
APP_ENV=production
APP_DEBUG=false
APP_URL=https://app.acme.example.com

# Endurecimiento opcional de seguridad (exec, shell_exec, etc.)
ENABLE_SECURITY_HARDENING=false

# Clave de Aplicación (se generará en el Paso 3)
APP_KEY=

# Conexión a Base de Datos (a través del proxy Split-Horizon)
DB_CONNECTION=pgsql
DB_HOST=stratum-database-nginx
DB_PORT=5432
DB_DATABASE=acme_laravel
DB_USERNAME=acme
DB_PASSWORD=<CONTRASEÑA_GENERADA_EN_PASO_1>

# Conexión a Redis Soberano (instancia local del inquilino)
REDIS_CLIENT=phpredis
REDIS_HOST=redis
REDIS_PORT=6379
REDIS_PASSWORD=<CONTRASEÑA_REDIS_LOCAL>

CACHE_STORE=redis
QUEUE_CONNECTION=redis
SESSION_DRIVER=redis
SESSION_LIFETIME=120
```

---

## 5. Paso 3: Generación de la Clave Criptográfica (APP_KEY)

Si no cuenta con una `APP_KEY` previamente generada, créela ejecutando un contenedor efímero:

```bash
APP_KEY=$(docker run --rm -v "$(pwd):/app" -w /app php:8.4-cli-alpine php -r "echo 'base64:'.base64_encode(random_bytes(32));")
echo "Generated APP_KEY: $APP_KEY"

# Insertar automáticamente en .env
sed -i "s|^APP_KEY=.*|APP_KEY=$APP_KEY|" .env
```

Verifique que el archivo `.env` ahora contiene el valor:
```bash
grep "^APP_KEY=" .env
```

---

## 6. Paso 4: Construcción y Puesta en Marcha

Inicie el contenedor de Laravel y su Redis asociado:

```bash
# Validar sintaxis y variables resueltas
docker compose config

### Modo A: Producción Soberana en Stratum (Recomendado)
En producción, Laravel se conecta automáticamente al Redis soberano de `stratum-org` y a la base de datos relacional (PostgreSQL/MySQL):

```bash
docker compose up -d --build
```

### Modo B: Staging / Pruebas Locales Autónomas (`--profile standalone`)
Si desea probar Laravel en local sin tener activa la isla `stratum-org`:
1. Descomente la directiva `ports:` en `docker-compose.yml` (`- "8000:80"`).
2. Ejecute con el perfil `standalone` (levanta un Redis local exclusivo):
```bash
docker compose --profile standalone up -d --build
```

### Verificación de Estado
```bash
docker compose ps
```
Debe observar los contenedores:
* En Producción: `stratum-app-<org>-laravel` en estado `Up (healthy)`.
* En Modo Standalone: `stratum-app-<org>-laravel` y `stratum-app-<org>-laravel-redis` en estado `Up (healthy)`.

---

## 7. Paso 5: Ejecución de Migraciones de Base de Datos

Una vez que el contenedor de Laravel y la base de datos estén listos, ejecute las migraciones en el entorno de producción:

```bash
docker compose exec app php artisan migrate --force
```

*(Opcional)* Si su aplicación cuenta con semillas de datos iniciales:
```bash
docker compose exec app php artisan db:seed --force
```

---

## 8. Paso 6: Publicación de la Ruta en la Isla Organizacional

Para permitir que el tráfico HTTP/S proveniente de Cloudflare Tunnel y el Gateway llegue a su contenedor de Laravel, registre la ruta en la isla `stratum-org`:

### Opción A: Usando `stratum-cli` (Recomendado)
```bash
stratum route add acme laravel stratum-app-acme-laravel:80 --domain app.acme.example.com
```

### Opción B: Edición Manual en la Isla Organizacional
Cree el archivo `/ruta/a/stratum-org/nginx/conf.d/laravel.conf`:

```nginx
server {
    listen 80;
    server_name app.acme.example.com;

    client_max_body_size 64M;

    location / {
        proxy_pass http://stratum-app-acme-laravel:80;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_connect_timeout 60s;
        proxy_read_timeout 300s;
    }
}
```

Recargue el Nginx de la isla:
```bash
docker exec stratum-org-isora-nginx nginx -s reload
```

---

## 9. Paso 7: Verificación Integral del Despliegue

Ejecute la siguiente secuencia de pruebas para certificar la salud de la aplicación:

### Prueba de Conectividad con Redis
```bash
docker compose exec app php artisan tinker --execute="Redis::ping();"
# Salida esperada: "+PONG" o "PONG"
```

### Prueba de Conexión a Base de Datos
```bash
docker compose exec app php artisan db:show
# Debe listar la conexión pgsql conectada a stratum-database-nginx
```

### Prueba de Salud HTTP Interna
```bash
docker compose exec app curl -I http://127.0.0.1/
# Debe retornar un código HTTP 200 OK o 302 Found
```

---

## 10. Operaciones, Colas y Mantenimiento

### Optimización de Caché en Producción
Tras cualquier despliegue o actualización de código, refresque las cachés de Laravel:
```bash
docker compose exec app php artisan optimize:clear
docker compose exec app php artisan config:cache
docker compose exec app php artisan route:cache
docker compose exec app php artisan view:cache
```

### Ejecución de Colas en Segundo Plano (Queue Worker)
Si su aplicación procesa tareas asíncronas, puede iniciar el worker como servicio secundario o ejecutarlo dentro del contenedor:
```bash
docker compose exec -d app php artisan queue:work --sleep=3 --tries=3 --max-time=3600
```

---

## 11. Resolución de Problemas Frecuentes (Troubleshooting)

### Error: `SQLSTATE[08006] [7] could not connect to server: Connection refused`
* **Causa:** El contenedor no puede resolver o comunicarse con `stratum-database-nginx`.
* **Solución:**
  1. Compruebe que el contenedor de Laravel esté conectado a la red `stratum_${TENANT_ORG}_internal`:
     ```bash
     docker network inspect stratum_isora_internal
     ```
  2. Verifique que el enrutador de la isla (`stratum-org-isora-nginx`) esté activo y con el módulo `stream` habilitado.

### Error: `No application encryption key has been specified`
* **Causa:** La variable `APP_KEY` está vacía en `.env` o no fue inyectada.
* **Solución:** Genere una clave con el procedimiento del Paso 3 y reinicie el contenedor con `docker compose up -d`.

### Error: `Permission denied` en carpetas `storage/` o `bootstrap/cache/`
* **Causa:** Los permisos del sistema de archivos no pertenecen al usuario del servidor web (`www-data`).
* **Solución:**
  ```bash
  docker compose exec app chown -R www-data:www-data /app/storage /app/bootstrap/cache
  docker compose exec app chmod -R 775 /app/storage /app/bootstrap/cache
  ```
