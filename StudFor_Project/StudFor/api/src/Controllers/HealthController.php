<?php
declare(strict_types=1);
namespace StudFor\Controllers;

use StudFor\Core\{Db, Env, Request, Response};

final class HealthController
{
    /** GET /api/v1/health - public; reports whether each dependency is reachable (no secrets). */
    public function index(Request $req): void
    {
        $db = true;
        try { Db::scalar('SELECT 1'); } catch (\Throwable $e) { $db = false; error_log('[StudFor] health: DB down'); }
        Response::json([
            'status'   => $db ? 'healthy' : 'degraded',
            'database' => $db ? 'up' : 'down',
            'storage'  => Env::get('STORAGE_DRIVER', 'local'),
            'ai'       => Env::get('AI_DRIVER', 'mock'),
            'time'     => gmdate('c'),
        ], 'API is running', $db ? 200 : 503);
    }
}
