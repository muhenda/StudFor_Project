<?php
declare(strict_types=1);
namespace StudFor\Core;

/** Throw this anywhere to produce a clean JSON error with the right HTTP status. */
final class HttpException extends \RuntimeException
{
    public function __construct(string $message, public readonly int $status = 400, public readonly array $errors = [])
    {
        parent::__construct($message);
    }

    public static function unauthorized(string $m = 'Authentication required'): self { return new self($m, 401); }
    public static function forbidden(string $m = 'You do not have access to this resource'): self { return new self($m, 403); }
    public static function notFound(string $m = 'Not found'): self { return new self($m, 404); }
    public static function invalid(array $errors, string $m = 'Validation failed'): self { return new self($m, 422, $errors); }
    public static function tooMany(string $m = 'Too many requests, please slow down'): self { return new self($m, 429); }
}
