<?php
declare(strict_types=1);
use StudFor\Controllers\{AiController, AuthController, HealthController, ResourceController};

/** @var StudFor\Core\Router $router  - every endpoint of the StudFor API lives here. */
$router->get('/api/v1/health', [HealthController::class, 'index']);

$router->post('/api/v1/auth/register', [AuthController::class, 'register']);
$router->post('/api/v1/auth/login',    [AuthController::class, 'login']);
$router->post('/api/v1/auth/logout',   [AuthController::class, 'logout']);
$router->get('/api/v1/me',             [AuthController::class, 'me']);

$router->get('/api/v1/subjects',                   [ResourceController::class, 'subjects']);
$router->get('/api/v1/resources',                  [ResourceController::class, 'index']);
$router->post('/api/v1/resources',                 [ResourceController::class, 'create']);
$router->post('/api/v1/resources/upload',          [ResourceController::class, 'upload']);   // declared before {id} routes
$router->get('/api/v1/resources/{id}',             [ResourceController::class, 'show']);
$router->get('/api/v1/resources/{id}/download',    [ResourceController::class, 'download']);
$router->post('/api/v1/resources/{id}/bookmark',   [ResourceController::class, 'bookmark']);
$router->delete('/api/v1/resources/{id}/bookmark', [ResourceController::class, 'unbookmark']);

$router->post('/api/v1/ai/chat',                   [AiController::class, 'chat']);
$router->get('/api/v1/ai/conversations',           [AiController::class, 'conversations']);
$router->get('/api/v1/ai/conversations/{id}',      [AiController::class, 'conversation']);
