<?php
declare(strict_types=1);
namespace StudFor\Core;

/** A small router: $router->get('/api/v1/resources/{id}', [Controller::class, 'method']) */
final class Router
{
    private array $routes = [];

    public function get(string $p, callable|array $h): void    { $this->add('GET', $p, $h); }
    public function post(string $p, callable|array $h): void   { $this->add('POST', $p, $h); }
    public function delete(string $p, callable|array $h): void { $this->add('DELETE', $p, $h); }

    private function add(string $method, string $pattern, callable|array $handler): void
    {
        // turn "/x/{id}" into a regex with a named group
        $regex = '#^' . preg_replace('#\{(\w+)\}#', '(?P<$1>[^/]+)', rtrim($pattern, '/')) . '/?$#';
        $this->routes[] = [$method, $regex, $handler];
    }

    public function dispatch(string $method, string $path): void
    {
        $pathMatched = false;
        foreach ($this->routes as [$m, $regex, $handler]) {
            if (!preg_match($regex, $path, $match)) continue;
            $pathMatched = true;
            if ($m !== $method) continue;
            $req = new Request();
            $req->params = array_filter($match, 'is_string', ARRAY_FILTER_USE_KEY);
            is_array($handler) ? (new $handler[0])->{$handler[1]}($req) : $handler($req);
            return;
        }
        throw $pathMatched ? new HttpException('Method not allowed', 405) : HttpException::notFound('Route not found');
    }
}
