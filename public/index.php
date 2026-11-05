<?php

/**
 * ============================================================================
 * STRATUM-LARAVEL — Enterprise Workload Entrypoint & Health Probe
 * Repository: stratum-laravel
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
$tenant = getenv('TENANT_ORG') ?: 'tenant';

// A. Laravel 11/12 Standard Up Endpoint & Gateway Readiness Probe
if ($uri === '/up' || $uri === '/ready') {
    http_response_code(200);
    header('Content-Type: application/json; charset=utf-8');
    echo json_encode([
        'status' => 'UP',
        'tenant' => $tenant,
        'timestamp' => gmdate('Y-m-d\TH:i:s\Z')
    ]);
    exit;
}

// B. Deep Infrastructure Health Check (PostgreSQL & Redis)
if ($uri === '/health') {
    $db_status = 'STANDBY';
    $redis_status = 'STANDBY';

    // Test PostgreSQL connectivity if pdo_pgsql extension and password are present
    if (extension_loaded('pdo_pgsql') && getenv('DB_PASSWORD')) {
        try {
            $host = getenv('DB_HOST') ?: 'stratum-database-nginx';
            $port = getenv('DB_PORT') ?: '5432';
            $database = getenv('DB_DATABASE') ?: "{$tenant}_db";
            $username = getenv('DB_USERNAME') ?: "{$tenant}_user";
            $password = getenv('DB_PASSWORD');
            $dsn = "pgsql:host={$host};port={$port};dbname={$database}";

            $pdo = new PDO($dsn, $username, $password, [
                PDO::ATTR_TIMEOUT => 2,
                PDO::ATTR_ERRMODE => PDO::ERRMODE_SILENT
            ]);
            $db_status = 'CONNECTED';
        } catch (\Throwable $e) {
            $db_status = 'UNREACHABLE';
        }
    }

    // Test Redis connectivity if phpredis extension and password are present
    if (extension_loaded('redis') && getenv('REDIS_PASSWORD')) {
        try {
            $host = getenv('REDIS_HOST') ?: 'redis';
            $port = (int)(getenv('REDIS_PORT') ?: 6379);
            $password = getenv('REDIS_PASSWORD');

            $redis = new Redis();
            if ($redis->connect($host, $port, 2.0)) {
                if ($redis->auth($password)) {
                    $redis_status = 'CONNECTED';
                }
                $redis->close();
            }
        } catch (\Throwable $e) {
            $redis_status = 'UNREACHABLE';
        }
    }

    http_response_code(200);
    header('Content-Type: application/json; charset=utf-8');
    echo json_encode([
        'status' => 'UP',
        'tenant' => $tenant,
        'environment' => getenv('APP_ENV') ?: 'production',
        'timestamp' => gmdate('Y-m-d\TH:i:s\Z'),
        'components' => [
            'database' => $db_status,
            'cache' => $redis_status
        ]
    ]);
    exit;
}

// C. Root Discovery Endpoint
http_response_code(200);
header('Content-Type: application/json; charset=utf-8');
echo json_encode([
    'service' => 'stratum-laravel',
    'workload' => 'laravel-app',
    'pattern' => 'Stratum Sovereign Consumer (Tier 3)',
    'revision' => '2.2.0',
    'status' => 'OPERATIONAL',
    'tenant' => $tenant,
    'environment' => getenv('APP_ENV') ?: 'production',
    'php_version' => PHP_VERSION,
    'slogan' => 'Isolation by design, not by discipline.'
]);
