<?php
declare(strict_types=1);
namespace StudFor\Services;

use StudFor\Core\{Db, Env, HttpException};

/** Simple DB-backed sliding-window limiter, e.g. RateLimiter::hit('login', $ip, 'RATE_LOGIN'). */
final class RateLimiter
{
    public static function hit(string $name, string $who, string $envPrefix): void
    {
        $max = Env::int($envPrefix . '_MAX', 30);
        $win = Env::int($envPrefix . '_WINDOW_SEC', 300);
        $bucket = "$name:$who";

        $count = (int) Db::scalar("SELECT COUNT(*) FROM rate_limits WHERE bucket = ? AND hit_at > NOW() - (? || ' seconds')::interval", [$bucket, $win]);
        if ($count >= $max) throw HttpException::tooMany();

        Db::run('INSERT INTO rate_limits (bucket) VALUES (?)', [$bucket]);
        if (random_int(1, 50) === 1) Db::run("DELETE FROM rate_limits WHERE hit_at < NOW() - INTERVAL '1 day'");  // housekeeping
    }
}
