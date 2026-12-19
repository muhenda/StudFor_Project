<?php
declare(strict_types=1);
namespace StudFor\Core;

/** Standard envelope: {"success":bool,"data":...,"message":"..."} */
final class Response
{
    public static function json(mixed $data = null, string $message = 'OK', int $status = 200): never
    {
        http_response_code($status);
        header('Content-Type: application/json; charset=utf-8');
        echo json_encode(['success' => true, 'data' => $data, 'message' => $message], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
        exit;
    }

    public static function error(string $message, int $status = 400, array $errors = []): never
    {
        http_response_code($status);
        header('Content-Type: application/json; charset=utf-8');
        $body = ['success' => false, 'data' => null, 'message' => $message];
        if ($errors) $body['errors'] = $errors;
        echo json_encode($body, JSON_UNESCAPED_UNICODE);
        exit;
    }
}
