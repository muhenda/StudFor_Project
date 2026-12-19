<?php
declare(strict_types=1);
namespace StudFor\Controllers;

use StudFor\Core\{Db, Request, Response};
use StudFor\Services\{AuthService, RateLimiter, Validator};

final class AuthController
{
    /** POST /api/v1/auth/register  {full_name, email, password} */
    public function register(Request $req): void
    {
        RateLimiter::hit('register', $req->ip(), 'RATE_LOGIN');
        $b = $req->body(); $v = Validator::make();
        $name = $v->string($b, 'full_name', 2, 120);
        $email = $v->email($b, 'email');
        $pass = $v->password($b, 'password');
        $v->check();
        Response::json(AuthService::register($name, $email, $pass), 'Account created', 201);
    }

    /** POST /api/v1/auth/login  {email, password} */
    public function login(Request $req): void
    {
        RateLimiter::hit('login', $req->ip(), 'RATE_LOGIN');     // brute-force protection
        $b = $req->body();
        $email = strtolower(trim((string) ($b['email'] ?? '')));
        $pass = (string) ($b['password'] ?? '');
        if ($email === '' || $pass === '') \StudFor\Core\Response::error('Email and password are required', 422);
        Response::json(AuthService::login($email, $pass), 'Signed in');
    }

    /** POST /api/v1/auth/logout - revokes the token server-side. */
    public function logout(Request $req): void
    {
        AuthService::require($req);
        AuthService::revoke($req);
        Response::json(null, 'Signed out');
    }

    /** GET /api/v1/me */
    public function me(Request $req): void
    {
        Response::json(AuthService::require($req));
    }
}
