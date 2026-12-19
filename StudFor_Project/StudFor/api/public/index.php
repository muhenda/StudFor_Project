<?php
declare(strict_types=1);
/**
 * Front controller. Apache's DocumentRoot must point at THIS folder (api/public),
 * so .env, src/ and storage_data/ are never reachable from the web.
 */
use StudFor\Core\{Env, Response, Router, HttpException};

// --- tiny PSR-4 style autoloader (no Composer needed) ---
spl_autoload_register(function (string $class): void {
    $prefix = 'StudFor\\';
    if (strncmp($class, $prefix, strlen($prefix)) !== 0) return;
    $file = __DIR__ . '/../src/' . str_replace('\\', '/', substr($class, strlen($prefix))) . '.php';
    if (is_file($file)) require $file;
});

Env::load(__DIR__ . '/../.env');
date_default_timezone_set('UTC');

// Never leak PHP errors to the client; log them instead.
ini_set('display_errors', '0');
error_reporting(E_ALL);

// CORS + preflight
header('Access-Control-Allow-Origin: ' . Env::get('CORS_ORIGIN', '*'));
header('Access-Control-Allow-Headers: Authorization, Content-Type');
header('Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS');
header('X-Content-Type-Options: nosniff');
if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }

try {
    $router = new Router();
    require __DIR__ . '/../config/routes.php';   // all endpoints are declared there
    $router->dispatch($_SERVER['REQUEST_METHOD'] ?? 'GET', parse_url($_SERVER['REQUEST_URI'] ?? '/', PHP_URL_PATH) ?: '/');
} catch (HttpException $e) {
    // Expected errors (400/401/403/404/422...) are safe to show.
    Response::error($e->getMessage(), $e->status, $e->errors);
} catch (Throwable $e) {
    // Unexpected: log the detail, return a generic message (no stack traces / secrets).
    error_log('[StudFor] ' . $e::class . ': ' . $e->getMessage() . ' @ ' . $e->getFile() . ':' . $e->getLine());
    Response::error('Internal server error', 500);
}
