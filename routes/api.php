<?php

use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\DashboardController;
use App\Http\Controllers\Api\DeviceTokenController;
use App\Http\Controllers\Api\IncidentReportController;
use App\Http\Controllers\Api\ServiceRequestController;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->name('api.v1.')->group(function (): void {
    Route::get('/health', [DashboardController::class, 'health'])->name('health');
    Route::get('/app-version', [DashboardController::class, 'appVersion'])->name('app-version');
    Route::get('/services', [DashboardController::class, 'services'])->name('services');
    Route::get('/civic-safety', [DashboardController::class, 'civicSafety'])->name('civic-safety');
    Route::match(['get', 'post'], '/civic-safety/sync', [DashboardController::class, 'syncCivicSafety'])
        ->middleware('throttle:12,1,api-civic-sync')
        ->name('civic-safety.sync');

    Route::post('/auth/login', [AuthController::class, 'login'])
        ->middleware('throttle:10,1,api-login')
        ->name('auth.login');
    Route::post('/auth/register', [AuthController::class, 'register'])
        ->middleware('throttle:10,1,api-register')
        ->name('auth.register');
    Route::post('/auth/forgot-password', [AuthController::class, 'forgotPassword'])
        ->middleware('throttle:3,1,api-forgot-password')
        ->name('auth.forgot-password');
    Route::post('/auth/reset-password', [AuthController::class, 'resetPassword'])
        ->middleware('throttle:5,1,api-reset-password')
        ->name('auth.reset-password');

    Route::middleware('auth.mobile')->group(function (): void {
        Route::get('/auth/me', [AuthController::class, 'me'])->name('auth.me');
        Route::post('/auth/logout', [AuthController::class, 'logout'])->name('auth.logout');
        Route::post('/devices/push-token', [DeviceTokenController::class, 'store'])
            ->middleware('throttle:30,1,api-push-token-store')
            ->name('devices.push-token.store');
        Route::delete('/devices/push-token', [DeviceTokenController::class, 'destroy'])
            ->middleware('throttle:30,1,api-push-token-destroy')
            ->name('devices.push-token.destroy');
        Route::post('/account/verify', [AuthController::class, 'verify'])
            ->middleware('throttle:10,1,api-account-verify')
            ->name('account.verify');

        Route::middleware('resident.verified')->group(function (): void {
            Route::get('/dashboard', [DashboardController::class, 'index'])->name('dashboard');
            Route::patch('/profile/password', [AuthController::class, 'updatePassword'])
                ->middleware('throttle:5,1,api-password-update')
                ->name('profile.password');

            Route::get('/requests', [ServiceRequestController::class, 'index'])->name('requests.index');
            Route::post('/requests/certificate', [ServiceRequestController::class, 'storeCertificate'])
                ->middleware('throttle:10,1,api-certificate-store')
                ->name('requests.certificate.store');
            Route::post('/requests/blotter', [ServiceRequestController::class, 'storeBlotter'])
                ->middleware('throttle:10,1,api-blotter-store')
                ->name('requests.blotter.store');
            Route::get('/requests/{serviceRequest}', [ServiceRequestController::class, 'show'])->name('requests.show');
            Route::post('/requests/{serviceRequest}/cash-payment', [ServiceRequestController::class, 'selectCashPayment'])
                ->middleware('throttle:10,1,api-payment-cash')
                ->name('requests.payment.cash');
            Route::post('/requests/{serviceRequest}/online-payment', [ServiceRequestController::class, 'startOnlinePayment'])
                ->middleware('throttle:10,1,api-payment-online')
                ->name('requests.payment.online');
            Route::get('/payments/{payment}/status', [ServiceRequestController::class, 'paymentStatus'])
                ->middleware('throttle:30,1,api-payment-status')
                ->name('payments.status');

            Route::get('/incidents', [IncidentReportController::class, 'index'])->name('incidents.index');
            Route::post('/incidents', [IncidentReportController::class, 'store'])
                ->middleware('throttle:10,1,api-incident-store')
                ->name('incidents.store');
            Route::get('/incidents/{incidentReport}', [IncidentReportController::class, 'show'])->name('incidents.show');
        });
    });
});
