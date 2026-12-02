<?php

namespace App\Http\Middleware;

use App\Models\MobileApiToken;
use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Symfony\Component\HttpFoundation\Response;

class AuthenticateMobileToken
{
    /**
     * Authenticate incoming API requests using a Bearer MobileApiToken.
     *
     * @param  Closure(Request): (Response)  $next
     */
    public function handle(Request $request, Closure $next): Response
    {
        $token = MobileApiToken::findValidToken($request->bearerToken());

        if ($token === null || $token->user === null) {
            return response()->json([
                'message' => 'Unauthenticated. Please sign in again.',
            ], 401);
        }

        $user = $token->user;
        $request->setUserResolver(static fn () => $user);
        $request->attributes->set('mobile_api_token', $token);
        Auth::setUser($user);

        if ($token->last_used_at === null || $token->last_used_at->lt(now()->subMinutes(5))) {
            $token->forceFill(['last_used_at' => now()])->saveQuietly();
        }

        return $next($request);
    }
}
