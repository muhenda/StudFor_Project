<?php
declare(strict_types=1);
namespace StudFor\Services;

use StudFor\Core\HttpException;

/** Server-side validation helpers. Never trust the client. Each throws a 422 with per-field messages. */
final class Validator
{
    private array $errors = [];

    public static function make(): self { return new self(); }

    public function string(array $d, string $f, int $min, int $max, bool $required = true): ?string
    {
        $v = isset($d[$f]) && is_scalar($d[$f]) ? trim((string) $d[$f]) : '';
        if ($v === '') {
            if ($required) $this->errors[$f] = 'is required';
            return null;
        }
        $len = mb_strlen($v);
        if ($len < $min || $len > $max) $this->errors[$f] = "must be between $min and $max characters";
        return $v;
    }

    public function email(array $d, string $f): ?string
    {
        $v = strtolower(trim((string) ($d[$f] ?? '')));
        if (!filter_var($v, FILTER_VALIDATE_EMAIL) || strlen($v) > 190) { $this->errors[$f] = 'must be a valid email'; return null; }
        return $v;
    }

    public function password(array $d, string $f): ?string
    {
        $v = (string) ($d[$f] ?? '');
        if (strlen($v) < 8 || !preg_match('/[A-Za-z]/', $v) || !preg_match('/\d/', $v)) {
            $this->errors[$f] = 'must be at least 8 characters and contain a letter and a digit';
            return null;
        }
        return $v;
    }

    public function oneOf(array $d, string $f, array $allowed, ?string $default = null): ?string
    {
        $v = $d[$f] ?? $default;
        if (!is_string($v) || !in_array($v, $allowed, true)) { $this->errors[$f] = 'must be one of: ' . implode(', ', $allowed); return null; }
        return $v;
    }

    public function optionalId(array $d, string $f): ?int
    {
        if (!isset($d[$f]) || $d[$f] === '') return null;
        if (!ctype_digit((string) $d[$f])) { $this->errors[$f] = 'must be a positive integer'; return null; }
        return (int) $d[$f];
    }

    /** Call last: throws if anything failed. */
    public function check(): void
    {
        if ($this->errors) throw HttpException::invalid($this->errors);
    }
}
