<?php

use App\Http\Controllers\AccountController;
use App\Http\Controllers\BlotterController;
use App\Http\Controllers\CertificateController;
use App\Http\Controllers\DashboardController;
use App\Http\Controllers\HomeController;
use App\Http\Controllers\HouseholdController;
use App\Http\Controllers\IncidentAlertContactController;
use App\Http\Controllers\IncidentReportEvidenceController;
use App\Http\Controllers\LiveStatusController;
use App\Http\Controllers\LoginController;
use App\Http\Controllers\MayaWebhookController;
use App\Http\Controllers\MobileAppDownloadController;
use App\Http\Controllers\NewPasswordController;
use App\Http\Controllers\OfficialController;
use App\Http\Controllers\PasswordResetLinkController;
use App\Http\Controllers\PaymentController;
use App\Http\Controllers\PayPalWebhookController;
use App\Http\Controllers\ProjectChatbotController;
use App\Http\Controllers\RegisterController;
use App\Http\Controllers\ResidentController;
use App\Http\Controllers\ResidentIncidentReportController;
use App\Http\Controllers\ResidentProfileController;
use App\Http\Controllers\ResidentRegistrationCodeController;
use App\Http\Controllers\ResidentServiceRequestController;
use App\Http\Controllers\StaffAdvisoryController;
use App\Http\Controllers\StaffIncidentReportController;
use App\Http\Controllers\StaffProfileController;
use App\Http\Controllers\StaffServiceRequestController;
use Illuminate\Support\Facades\Route;

Route::get('/', [HomeController::class, 'index'])->name('home');
Route::get('/download/android', MobileAppDownloadController::class)
    ->middleware('throttle:30,1,download-android')->name('download.android');
Route::post('/chatbot/reply', ProjectChatbotController::class)
    ->middleware('throttle:8,1,chatbot-reply')->name('chatbot.reply');
Route::get('/chatbot/history', [ProjectChatbotController::class, 'history'])
    ->middleware('throttle:60,1,chatbot-history')->name('chatbot.history');
Route::redirect('/home', '/');
Route::redirect('/portal', '/');

Route::post('/payments/webhook/paypal', PayPalWebhookController::class)
    ->name('payments.webhook.paypal');
Route::get('/payments/paypal/{payment}/return', [PaymentController::class, 'paypalReturn'])
    ->middleware('throttle:20,1,paypal-return')
    ->name('payments.paypal.return');
Route::get('/payments/paypal/{payment}/cancel', [PaymentController::class, 'paypalCancel'])
    ->middleware('throttle:20,1,paypal-cancel')
    ->name('payments.paypal.cancel');
Route::post('/payments/webhook/maya', MayaWebhookController::class)
    ->name('payments.webhook.maya');
Route::get('/payments/maya/{payment}/return', [PaymentController::class, 'mayaReturn'])
    ->middleware('throttle:20,1,maya-return')
    ->name('payments.maya.return');
Route::get('/payments/maya/{payment}/failure', [PaymentController::class, 'mayaFailure'])
    ->middleware('throttle:20,1,maya-failure')
    ->name('payments.maya.failure');
Route::get('/payments/maya/{payment}/cancel', [PaymentController::class, 'mayaCancel'])
    ->middleware('throttle:20,1,maya-cancel')
    ->name('payments.maya.cancel');

Route::middleware('guest')->group(function (): void {
    Route::get('/login', [LoginController::class, 'create'])->name('login');
    Route::post('/login', [LoginController::class, 'store'])
        ->middleware('throttle:5,1,web-login')->name('login.store');
    Route::get('/forgot-password', [PasswordResetLinkController::class, 'create'])->name('password.request');
    Route::post('/forgot-password', [PasswordResetLinkController::class, 'store'])
        ->middleware('throttle:3,1,web-forgot-password')->name('password.email');
    Route::get('/reset-password/{token}', [NewPasswordController::class, 'create'])->name('password.reset');
    Route::post('/reset-password', [NewPasswordController::class, 'store'])
        ->middleware('throttle:5,1,web-reset-password')->name('password.update');
    Route::get('/register', [RegisterController::class, 'create'])->name('register');
    Route::post('/register', [RegisterController::class, 'store'])
        ->middleware('throttle:5,1,web-register')->name('register.store');
});

Route::middleware('auth')->group(function (): void {
    Route::get('/account', [AccountController::class, 'index'])->name('account');
    Route::post('/account/verify', [AccountController::class, 'verify'])
        ->middleware('throttle:5,1,web-account-verify')->name('account.verify');
    Route::post('/logout', [LoginController::class, 'destroy'])->name('logout');
    Route::get('/incident-evidence/{incidentReport}', IncidentReportEvidenceController::class)
        ->name('incident-reports.evidence');
});

Route::middleware(['auth', 'resident.verified'])->group(function (): void {
    Route::get('/account/live-status', [LiveStatusController::class, 'resident'])
        ->middleware('throttle:90,1,resident-live-status')->name('account.live-status');
    Route::get('/account/profile', [ResidentProfileController::class, 'edit'])->name('account.profile.edit');
    Route::patch('/account/profile/password', [ResidentProfileController::class, 'updatePassword'])
        ->middleware('throttle:5,1,resident-password-update')->name('account.profile.password.update');
    Route::get('/account/requests', [ResidentServiceRequestController::class, 'index'])->name('account.requests.index');
    Route::get('/account/requests/certificate', [ResidentServiceRequestController::class, 'createCertificate'])->name('account.requests.certificate.create');
    Route::post('/account/requests/certificate', [ResidentServiceRequestController::class, 'storeCertificate'])
        ->middleware('throttle:5,1,resident-certificate-store')->name('account.requests.certificate.store');
    Route::get('/account/requests/blotter', [ResidentServiceRequestController::class, 'createBlotter'])->name('account.requests.blotter.create');
    Route::post('/account/requests/blotter', [ResidentServiceRequestController::class, 'storeBlotter'])
        ->middleware('throttle:5,1,resident-blotter-store')->name('account.requests.blotter.store');
    Route::get('/account/requests/{serviceRequest}', [ResidentServiceRequestController::class, 'show'])->name('account.requests.show');
    Route::get('/account/requests/{serviceRequest}/live-status', [ResidentServiceRequestController::class, 'liveStatus'])
        ->middleware('throttle:60,1,resident-request-live-status')->name('account.requests.live-status');
    Route::post('/account/requests/{serviceRequest}/payment', [PaymentController::class, 'store'])
        ->middleware('throttle:10,1,resident-payment-store')->name('account.requests.payment.store');
    Route::post('/account/requests/{serviceRequest}/cash-payment', [PaymentController::class, 'storeCash'])
        ->middleware('throttle:10,1,resident-cash-payment-store')->name('account.requests.cash-payment.store');
    Route::get('/account/payments/{payment}/status', [PaymentController::class, 'status'])
        ->middleware('throttle:30,1,resident-payment-status')->name('account.payments.status');
    Route::get('/account/payments/{payment}/return', [PaymentController::class, 'returnFromCheckout'])
        ->middleware('throttle:10,1,resident-payment-return')->name('account.payments.return');
    Route::get('/account/incidents', [ResidentIncidentReportController::class, 'index'])->name('account.incidents.index');
    Route::get('/account/incidents/create', [ResidentIncidentReportController::class, 'create'])->name('account.incidents.create');
    Route::post('/account/incidents', [ResidentIncidentReportController::class, 'store'])
        ->middleware('throttle:5,1,resident-incident-store')->name('account.incidents.store');
    Route::get('/account/incidents/{incidentReport}', [ResidentIncidentReportController::class, 'show'])->name('account.incidents.show');
});

Route::middleware('staff.session')->group(function (): void {
    Route::get('/live-status', [LiveStatusController::class, 'staff'])
        ->middleware('throttle:90,1,staff-live-status')->name('staff.live-status');
    Route::get('/dashboard', [DashboardController::class, 'index'])->name('dashboard');
    Route::get('/profile', [StaffProfileController::class, 'edit'])->name('profile.edit');
    Route::patch('/profile', [StaffProfileController::class, 'update'])->name('profile.update');
    Route::patch('/profile/password', [StaffProfileController::class, 'updatePassword'])
        ->middleware('throttle:5,1,staff-password-update')->name('profile.password.update');
    Route::resource('residents', ResidentController::class);
    Route::post('/residents/{resident}/registration-code', [ResidentRegistrationCodeController::class, 'store'])
        ->name('residents.registration-code.store');
    Route::get('/service-requests', [StaffServiceRequestController::class, 'index'])->name('service-requests.index');
    Route::get('/advisories', [StaffAdvisoryController::class, 'index'])->name('advisories.index');
    Route::post('/advisories', [StaffAdvisoryController::class, 'store'])
        ->middleware('throttle:15,1,staff-advisory-store')->name('advisories.store');
    Route::post('/advisories/refresh', [StaffAdvisoryController::class, 'refresh'])
        ->middleware('throttle:10,1,staff-advisory-refresh')->name('advisories.refresh');
    Route::post('/advisories/simulate', [StaffAdvisoryController::class, 'simulate'])
        ->middleware('throttle:10,1,staff-advisory-simulate')->name('advisories.simulate');
    Route::patch('/advisories/{advisory}/toggle', [StaffAdvisoryController::class, 'toggle'])->name('advisories.toggle');
    Route::delete('/advisories/{advisory}', [StaffAdvisoryController::class, 'destroy'])->name('advisories.destroy');
    Route::get('/pickup-pass/lookup', [StaffServiceRequestController::class, 'verifyPickupPass'])
        ->middleware('throttle:60,1,staff-pickup-pass-lookup')->name('pickup-pass.lookup');
    Route::get('/service-requests/live-status', [StaffServiceRequestController::class, 'indexLiveStatus'])
        ->middleware('throttle:60,1,staff-requests-live-status')->name('service-requests.live-status.index');
    Route::get('/service-requests/{serviceRequest}', [StaffServiceRequestController::class, 'show'])->name('service-requests.show');
    Route::get('/service-requests/{serviceRequest}/live-status', [StaffServiceRequestController::class, 'liveStatus'])
        ->middleware('throttle:60,1,staff-request-live-status')->name('service-requests.live-status');
    Route::post('/service-requests/{serviceRequest}/review', [StaffServiceRequestController::class, 'review'])->name('service-requests.review');
    Route::post('/payments/{payment}/cash/confirm', [PaymentController::class, 'confirmCash'])
        ->name('payments.cash.confirm');
    Route::get('/incident-reports', [StaffIncidentReportController::class, 'index'])->name('incident-reports.index');
    Route::get('/incident-reports/alert-contacts', [IncidentAlertContactController::class, 'index'])
        ->name('incident-report-contacts.index');
    Route::patch('/incident-reports/alert-contacts/{team}', [IncidentAlertContactController::class, 'update'])
        ->name('incident-report-contacts.update');
    Route::get('/incident-reports/{incidentReport}', [StaffIncidentReportController::class, 'show'])->name('incident-reports.show');
    Route::post('/incident-reports/{incidentReport}/status', [StaffIncidentReportController::class, 'update'])
        ->name('incident-reports.update');
    Route::resource('households', HouseholdController::class);
    Route::post('/blotters/{blotter}/status', [BlotterController::class, 'updateStatus'])
        ->name('blotters.status.update');
    Route::resource('blotters', BlotterController::class);
    Route::resource('officials', OfficialController::class)->except(['show']);
    Route::post('/certificates/{certificate}/print', [CertificateController::class, 'recordPrint'])
        ->middleware('throttle:60,1,staff-certificate-print')->name('certificates.print');
    Route::post('/certificates/{certificate}/release', [CertificateController::class, 'release'])
        ->middleware('throttle:30,1,staff-certificate-release')->name('certificates.release');
    Route::resource('certificates', CertificateController::class)->except(['edit', 'update']);
});
