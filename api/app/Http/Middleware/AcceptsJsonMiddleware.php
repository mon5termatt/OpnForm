<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class AcceptsJsonMiddleware
{
    /**
     * Handle an incoming request.
     *
     * @param  \Closure(\Illuminate\Http\Request): (\Illuminate\Http\Response|\Illuminate\Http\RedirectResponse)  $next
     */
    public function handle(Request $request, Closure $next): Response
    {
        if ($this->preservesClientAccept($request)) {
            return $next($request);
        }

        $request->headers->set('Accept', 'application/json');

        return $next($request);
    }

    private function preservesClientAccept(Request $request): bool
    {
        return $request->is('mcp')
            || $request->is('oauth/authorize')
            || $request->is('oauth/authorize/*');
    }
}
