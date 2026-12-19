<?php
declare(strict_types=1);
namespace StudFor\Services;

use StudFor\Core\{Db, Env, HttpException, Request};

/**
 * Authentication = "who are you?"   (login, tokens)
 * Authorization  = "what may you do?" (roles, see ResourceService::canAccess)
 */
final class AuthService
{
    public static function register(string $name, string $email, string $password): array
    {
        if (Db::scalar('SELECT 1 FROM users WHERE email = ?', [$email])) {
            throw HttpException::invalid(['email' => 'is already registered']);
        }
        $pdo = Db::pdo();
        $pdo->beginTransaction();
        try {
            $id = (int) Db::scalar('INSERT INTO users (full_name, email, password_hash) VALUES (?,?,?) RETURNING id',
                [$name, $email, password_hash($password, PASSWORD_DEFAULT)]);
            // Self-registration ALWAYS yields the least-privileged role.
            Db::run("INSERT INTO user_roles (user_id, role_id) SELECT ?, id FROM roles WHERE role_name = 'student'", [$id]);
            $pdo->commit();
        } catch (\Throwable $e) { $pdo->rollBack(); throw $e; }
        return self::issueToken($id);
    }

    public static function login(string $email, string $password): array
    {
        $u = Db::one('SELECT id, password_hash, status FROM users WHERE email = ?', [$email]);
        // Same message for "unknown email" and "wrong password" so attackers can't enumerate accounts.
        if (!$u || !password_verify($password, $u['password_hash']) || $u['status'] !== 'active') {
            throw HttpException::unauthorized('Invalid email or password');
        }
        if (password_needs_rehash($u['password_hash'], PASSWORD_DEFAULT)) {
            Db::run('UPDATE users SET password_hash = ? WHERE id = ?', [password_hash($password, PASSWORD_DEFAULT), $u['id']]);
        }
        return self::issueToken((int) $u['id']);
    }

    /** Creates a random token, stores only its SHA-256 hash, and returns token + user info. */
    private static function issueToken(int $userId): array
    {
        $token = bin2hex(random_bytes(32));
        $ttl = Env::int('TOKEN_TTL_HOURS', 12);
        Db::run("INSERT INTO api_tokens (user_id, token_hash, expires_at) VALUES (?,?, NOW() + (? || ' hours')::interval)",
            [$userId, hash('sha256', $token), $ttl]);
        return ['token' => $token, 'expires_in' => $ttl * 3600, 'user' => self::publicUser($userId)];
    }

    public static function publicUser(int $id): array
    {
        $u = Db::one('SELECT id, full_name, email, created_at FROM users WHERE id = ?', [$id]);
        $u['roles'] = array_column(Db::all('SELECT r.role_name FROM user_roles ur JOIN roles r ON r.id = ur.role_id WHERE ur.user_id = ?', [$id]), 'role_name');
        return $u;
    }

    /** Middleware-style guard: call at the top of every protected endpoint. */
    public static function require(Request $req): array
    {
        $token = $req->bearerToken();
        if (!$token) throw HttpException::unauthorized();
        $row = Db::one('SELECT user_id FROM api_tokens WHERE token_hash = ? AND revoked_at IS NULL AND expires_at > NOW()', [hash('sha256', $token)]);
        if (!$row) throw HttpException::unauthorized('Session expired, please sign in again');
        $user = self::publicUser((int) $row['user_id']);
        $req->user = $user;
        return $user;
    }

    public static function revoke(Request $req): void
    {
        if ($t = $req->bearerToken()) Db::run('UPDATE api_tokens SET revoked_at = NOW() WHERE token_hash = ?', [hash('sha256', $t)]);
    }

    public static function hasRole(array $user, string ...$roles): bool
    {
        return (bool) array_intersect($roles, $user['roles']);
    }
}
