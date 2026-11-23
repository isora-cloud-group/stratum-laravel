<?php

/**
 * ============================================================================
 * STRATUM-LARAVEL — Enterprise Workload Entrypoint & Health Probe
 * Repository: stratum-laravel (v3.1.0)
 * Isolation by design, not by discipline.
 * ============================================================================
 */

define('LARAVEL_START', microtime(true));

// 1. Maintenance Mode Handler
if (file_exists($maintenance = __DIR__ . '/../storage/framework/maintenance.php')) {
    require $maintenance;
}

// 2. Composer Autoloader (if vendor directory exists)
if (file_exists(__DIR__ . '/../vendor/autoload.php')) {
    require __DIR__ . '/../vendor/autoload.php';
}

// 3. Full Laravel Application Bootstrap (if application code is mounted)
if (file_exists(__DIR__ . '/../bootstrap/app.php')) {
    $app = require_once __DIR__ . '/../bootstrap/app.php';
    if (class_exists('Illuminate\Http\Request')) {
        $app->handleRequest(\Illuminate\Http\Request::capture());
        exit;
    }
}

// ----------------------------------------------------------------------------
// 4. Stratum Native Diagnostic & Health Controller
// Provides immediate container health, readiness probes, and service identity
// ----------------------------------------------------------------------------
$uri = parse_url($_SERVER['REQUEST_URI'] ?? '/', PHP_URL_PATH);
$tenant = getenv('TENANT_ORG') ?: 'default';
$project = getenv('APP_PROJECT') ?: 'laravel';

// A. Laravel 11/12 Standard Up Endpoint & Gateway Readiness Probe
if ($uri === '/up' || $uri === '/ready') {
    http_response_code(200);
    header('Content-Type: application/json; charset=utf-8');
    echo json_encode([
        'status' => 'UP',
        'project' => $project,
        'tenant' => $tenant,
        'timestamp' => gmdate('Y-m-d\TH:i:s\Z')
    ]);
    exit;
}

// B. Deep Infrastructure Health Check (PostgreSQL & Valkey RESP)
if ($uri === '/health') {
    $db_status = 'STANDBY';
    $cache_status = 'STANDBY';
    $cache_store = strtolower(getenv('CACHE_STORE') ?: 'redis');

    $db_password = getenv('DB_PASSWORD') ?: '';
    if (extension_loaded('pdo_pgsql') && $db_password !== '') {
        try {
            $host = getenv('DB_HOST') ?: 'stratum-database-nginx';
            $port = getenv('DB_PORT') ?: '5432';
            $database = getenv('DB_NAME') ?: getenv('DB_DATABASE') ?: "{$tenant}_{$project}";
            $username = getenv('DB_USER') ?: getenv('DB_USERNAME') ?: "{$tenant}_{$project}";
            $sslmode = getenv('DB_SSLMODE') ?: 'prefer';
            $dsn = "pgsql:host={$host};port={$port};dbname={$database};sslmode={$sslmode}";

            $pdo = new PDO($dsn, $username, $db_password, [
                PDO::ATTR_TIMEOUT => 2,
                PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION
            ]);
            $pdo->query('SELECT 1');
            $db_status = 'CONNECTED';
        } catch (\Throwable $e) {
            $db_status = 'UNREACHABLE';
        }
    }

    // Test Valkey connectivity via phpredis RESP client (Redis class used nominatively for RESP protocol)
    $cache_user = getenv('CACHE_USER') ?: getenv('REDIS_USERNAME') ?: '';
    $cache_password = getenv('CACHE_PASSWORD') ?: getenv('REDIS_PASSWORD') ?: '';
    $cache_prefix = getenv('CACHE_PREFIX') ?: getenv('REDIS_PREFIX') ?: '';
    if (in_array($cache_store, ['database', 'file', 'array', 'null'], true)) {
        $cache_status = 'DISABLED';
    } elseif (extension_loaded('redis') && $cache_password !== '') {
        try {
            $cache_host = getenv('CACHE_HOST') ?: getenv('REDIS_HOST') ?: 'valkey';
            $cache_port = (int)(getenv('CACHE_PORT') ?: getenv('REDIS_PORT') ?: 6379);

            $client = new Redis();
            if ($client->connect($cache_host, $cache_port, 2.0)) {
                $auth_ok = $cache_user !== ''
                    ? $client->auth([$cache_user, $cache_password])
                    : $client->auth($cache_password);
                if ($auth_ok) {
                    if ($cache_prefix !== '') {
                        $client->setOption(Redis::OPT_PREFIX, $cache_prefix);
                    }
                    $pong = $client->ping();
                    if ($pong === true || (is_string($pong) && stripos($pong, 'PONG') !== false)) {
                        $cache_status = 'CONNECTED';
                    } else {
                        $cache_status = 'UNREACHABLE';
                    }
                } else {
                    $cache_status = 'UNREACHABLE';
                }
                $client->close();
            } else {
                $cache_status = 'UNREACHABLE';
            }
        } catch (\Throwable $e) {
            $cache_status = 'UNREACHABLE';
        }
    }

    $healthy = ($db_status !== 'UNREACHABLE' && $cache_status !== 'UNREACHABLE');
    http_response_code($healthy ? 200 : 503);
    header('Content-Type: application/json; charset=utf-8');
    echo json_encode([
        'status' => $healthy ? 'UP' : 'DEGRADED',
        'project' => $project,
        'tenant' => $tenant,
        'environment' => getenv('APP_ENV') ?: 'production',
        'timestamp' => gmdate('Y-m-d\TH:i:s\Z'),
        'components' => [
            'database' => $db_status,
            'valkey' => $cache_status,
            'cache_store' => $cache_store
        ]
    ]);
    exit;
}

// C. Root Discovery Endpoint (without exposing PHP version fingerprint)
http_response_code(200);
header('Content-Type: application/json; charset=utf-8');
echo json_encode([
    'service' => 'stratum-laravel',
    'workload' => 'laravel-app',
    'pattern' => 'Stratum Sovereign Consumer (Tier 3)',
    'revision' => '3.1.0',
    'status' => 'OPERATIONAL',
    'project' => $project,
    'tenant' => $tenant,
    'environment' => getenv('APP_ENV') ?: 'production',
    'slogan' => 'Isolation by design, not by discipline.'
]);
