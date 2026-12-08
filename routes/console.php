<?php

use App\Http\PayPal;
use App\Http\PayPalPayments;
use App\Models\Payment;
use App\Models\User;
use App\Support\CivicAdvisoryAutoPublisher;
use App\Support\CivicSafetyMonitor;
use App\Support\FirebaseCloudMessaging;
use Illuminate\Console\Command;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Foundation\Inspiring;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Schedule;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpKernel\Exception\HttpExceptionInterface;

Artisan::command('inspire', function () {
    $this->comment(Inspiring::quote());
})->purpose('Display an inspiring quote');

Artisan::command('payments:sync {--limit=20 : Maximum pending payments to check}', function (PayPalPayments $payments): int {
    if (! $payments->gateway->isConfigured()) {
        $this->error('Online payment is not configured yet. Set the PayPal client credentials first.');

        return Command::FAILURE;
    }

    $limit = filter_var($this->option('limit'), FILTER_VALIDATE_INT);
    if ($limit === false || $limit < 1 || $limit > 100) {
        $this->error('The limit must be between 1 and 100.');

        return Command::FAILURE;
    }

    $pending = Payment::query()->where('provider', Payment::PROVIDER_PAYPAL)
        ->where('status', Payment::STATUS_PENDING)->whereNotNull('provider_reference')
        ->where('provider_livemode', $payments->gateway->isLiveMode())
        ->where(function (Builder $query): void {
            $query->whereNull('provider_checked_at')->orWhere('provider_checked_at', '<=', now()->subSeconds(30));
        })->orderBy('provider_checked_at')->orderBy('id')->limit($limit)->get();
    $failures = 0;
    foreach ($pending as $payment) {
        try {
            $payments->synchronize($payment);
        } catch (ValidationException|HttpExceptionInterface) {
            $failures++;
            Log::warning('A pending payment could not be synchronized.', ['payment_id' => $payment->public_id]);
        }
    }

    $this->info("{$pending->count()} payment record(s) checked; {$failures} could not be confirmed.");

    return $failures === 0 ? Command::SUCCESS : Command::FAILURE;
})->purpose('Confirm pending PayPal payments and close expired checkouts');

Schedule::command('payments:sync')->everyMinute()->withoutOverlapping(30)
    ->when(fn (): bool => app(PayPal::class)->isConfigured());

Artisan::command('civic-safety:sync', function (CivicSafetyMonitor $monitor): int {
    $snapshot = $monitor->snapshot(forceRefresh: true);
    $published = (int) ($snapshot['auto_published_count'] ?? 0);
    $this->info("Civic safety feeds synced ({$snapshot['overall_label']}); {$published} advisory auto-published.");

    return Command::SUCCESS;
})->purpose('Scan live weather, Taal Vog, USGS seismic, and social/news suspension feeds and auto-publish alerts');

Artisan::command('civic-safety:simulate {scenario=social_suspension : social_suspension|heat_danger|taal_vog|taal_eruption|earthquake} {--email : Also send email alerts to all residents}', function (CivicAdvisoryAutoPublisher $publisher): int {
    $scenario = (string) $this->argument('scenario');
    if (! in_array($scenario, ['social_suspension', 'heat_danger', 'taal_vog', 'taal_eruption', 'earthquake'], true)) {
        $this->error('Scenario must be one of: social_suspension, heat_danger, taal_vog, taal_eruption, earthquake.');

        return Command::FAILURE;
    }

    $advisory = $publisher->simulateScenario($scenario, (bool) $this->option('email'));
    $this->info("Auto-published simulated alert #{$advisory->id}: {$advisory->title}");

    return Command::SUCCESS;
})->purpose('Simulate an auto-detected civic emergency or #WalangPasok alert for testing');

Schedule::command('civic-safety:sync')->everyTenMinutes()->withoutOverlapping(15)
    ->when(fn (): bool => (bool) config('civic_safety.live_fetch', true));

Artisan::command('push:test {email : Resident account email} {--urgent : Send as an urgent Walang Pasok alert}', function (FirebaseCloudMessaging $fcm): int {
    if (! $fcm->isConfigured()) {
        $this->error('Firebase Cloud Messaging is not configured. Set FIREBASE_CREDENTIALS_JSON (or FIREBASE_CREDENTIALS_PATH) first.');

        return Command::FAILURE;
    }

    $email = trim((string) $this->argument('email'));
    $user = User::query()->where('email', $email)->first();
    if ($user === null) {
        $this->error("No user found for {$email}.");

        return Command::FAILURE;
    }

    $urgent = (bool) $this->option('urgent');
    $sent = $fcm->sendToUser(
        user: $user,
        title: $urgent ? 'URGENT: WALANG PASOK Test Alert' : 'Kay-Anlog Connect Test Push',
        body: $urgent
            ? 'Live lock-screen push test: automatic Calamba / Laguna class suspension alert is working.'
            : 'Real-time mobile push notifications are connected to your Kay-Anlog Connect account.',
        data: ['type' => $urgent ? 'civic_advisory' : 'test'],
        urgent: $urgent,
    );

    if ($sent === 0) {
        $this->warn("No registered mobile devices found for {$email} (sign in on Android v1.0.9+ first).");

        return Command::SUCCESS;
    }

    $this->info("Sent test push to {$sent} device(s) for {$email}.");

    return Command::SUCCESS;
})->purpose('Send a live FCM test push notification to a resident email');
