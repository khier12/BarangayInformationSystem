<?php

use App\Http\Middleware\AuthenticateMobileToken;
use App\Http\Middleware\EnsureStaffSession;
use App\Http\Middleware\EnsureVerifiedResident;
use App\Http\Middleware\SecurityHeaders;
use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;
use Illuminate\Http\Exceptions\ThrottleRequestsException;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Routing\Middleware\ThrottleRequests;

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__.'/../routes/web.php',
        api: __DIR__.'/../routes/api.php',
        commands: __DIR__.'/../routes/console.php',
        health: '/up',
    )
    ->withMiddleware(function (Middleware $middleware): void {
        $middleware->trustProxies(at: '*');
        $middleware->append(SecurityHeaders::class);
        $middleware->preventRequestForgery(except: [
            'payments/webhook/paypal',
            'payments/webhook/maya',
        ]);

        $middleware->alias([
            'auth.mobile' => AuthenticateMobileToken::class,
            'staff.session' => EnsureStaffSession::class,
            'resident.verified' => EnsureVerifiedResident::class,
        ]);

        $middleware->prependToPriorityList(ThrottleRequests::class, AuthenticateMobileToken::class);

        $middleware->redirectUsersTo(fn (Request $request): string => $request->user()->role === 'staff'
            ? route('dashboard')
            : route('account'));
    })
    ->withExceptions(function (Exceptions $exceptions): void {
        $exceptions->dontFlash(['registration_code']);
        $exceptions->render(function (ThrottleRequestsException $exception, Request $request): ?RedirectResponse {
            if (! $request->routeIs('login.store') || $request->expectsJson()) {
                return null;
            }

            $retryAfter = max(1, (int) ($exception->getHeaders()['Retry-After'] ?? 60));
            $email = $request->input('email');

            return redirect()->route('login')
                ->withInput(['email' => is_string($email) ? $email : ''])
                ->with('warning', "Too many sign-in attempts. Please wait {$retryAfter} seconds, then try again.");
        });
        $exceptions->shouldRenderJsonWhen(
            fn (Request $request) => $request->is('api/*', 'payments/webhook/*') || $request->expectsJson(),
        );
    })->create();
