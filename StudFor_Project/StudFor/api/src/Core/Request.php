<?php
declare(strict_types=1);
namespace StudFor\Core;

/** Wraps the incoming HTTP request: JSON body, query, headers, route params and the authenticated user. */
final class Request
{
    public array $params = [];        // route params such as {id}
    public ?array $user = null;       // filled by Auth::require()
    private ?array $json = null;

    public function query(string $key, ?string $default = null): ?string
    {
        $v = $_GET[$key] ?? $default;
        return is_string($v) ? trim($v) : $default;
    }

    public function body(): array
    {
        if ($this->json === null) {
            $raw = file_get_contents('php://input') ?: '';
            $d = $raw !== '' ? json_decode($raw, true) : [];
            $this->json = is_array($d) ? $d : [];
        }
        return $this->json;
    }

    public function input(string $key, mixed $default = null): mixed
    {
        return $this->body()[$key] ?? $_POST[$key] ?? $default;
    }

    public function bearerToken(): ?string
    {
        $h = $_SERVER['HTTP_AUTHORIZATION'] ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION'] ?? '';
        if (!$h && function_exists('getallheaders')) {
            foreach (getallheaders() as $k => $v) if (strcasecmp($k, 'Authorization') === 0) $h = $v;
        }
        return preg_match('/^Bearer\s+(\S+)$/i', (string) $h, $m) ? $m[1] : null;
    }

    public function ip(): string
    {
        return $_SERVER['REMOTE_ADDR'] ?? '0.0.0.0';
    }

    public function id(): int
    {
        $id = $this->params['id'] ?? '';
        if (!ctype_digit((string) $id)) throw HttpException::invalid(['id' => 'must be a positive integer']);
        return (int) $id;
    }
}
