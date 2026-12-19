<?php
declare(strict_types=1);
namespace StudFor\Core;

/** Reads the .env file once and exposes values (real environment variables win). */
final class Env
{
    private static array $vars = [];

    public static function load(string $path): void
    {
        if (!is_file($path)) return;
        foreach (file($path, FILE_IGNORE_NEW_LINES | FILE_SKIP_EMPTY_LINES) as $line) {
            $line = trim($line);
            if ($line === '' || $line[0] === '#' || !str_contains($line, '=')) continue;
            [$k, $v] = explode('=', $line, 2);
            $v = trim(preg_replace('/\s+#.*$/', '', $v));      // strip trailing comments
            self::$vars[trim($k)] = trim($v, "\"'");
        }
    }

    public static function get(string $key, ?string $default = null): ?string
    {
        $real = getenv($key);
        return $real !== false ? $real : (self::$vars[$key] ?? $default);
    }

    public static function int(string $key, int $default): int
    {
        return (int) (self::get($key) ?? $default);
    }

    public static function bool(string $key, bool $default = false): bool
    {
        $v = self::get($key);
        return $v === null ? $default : in_array(strtolower($v), ['1', 'true', 'yes', 'on'], true);
    }
}
