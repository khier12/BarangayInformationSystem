<?php

use App\Http\PayPal;
use App\Http\PayPalPayments;
use App\Models\BarangayAdvisory;
use App\Models\CivicFeedAnalysis;
use App\Models\Payment;
use App\Models\User;
use App\Support\CivicAdvisoryAutoPublisher;
use App\Support\CivicSafetyMonitor;
use App\Support\FirebaseCloudMessaging;
use App\Support\PhilippineHolidayProvider;
use App\Support\WalangPasokAiClassifier;
use Illuminate\Console\Command;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Foundation\Inspiring;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Cache;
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

Artisan::command('civic-safety:sync {--dry-run : Preview AI classification & holiday checks without saving advisories or sending push/emails} {--demo : Run 6 live test scenarios (May Pasok, wrong city, F2F only, duplicate, edited/lifted, Calamba holiday) in dry-run mode} {--date= : Optional Asia/Manila date (YYYY-MM-DD) for holiday calendar checks}', function (
    CivicSafetyMonitor $monitor,
    WalangPasokAiClassifier $classifier,
    PhilippineHolidayProvider $holidays,
): int {
    $dryRun = (bool) $this->option('dry-run') || (bool) $this->option('demo');
    $dateInput = $this->option('date');
    $referenceDate = null;

    if (filled($dateInput)) {
        try {
            $referenceDate = Carbon::createFromFormat('Y-m-d', (string) $dateInput, 'Asia/Manila')->startOfDay();
        } catch (Throwable) {
            $this->error('Invalid --date format. Expected YYYY-MM-DD (e.g. 2026-06-19).');

            return Command::FAILURE;
        }
    }

    if ((bool) $this->option('demo')) {
        $this->info('Kay-Anlog Connect — Smart #WalangPasok & Holiday AI Detector (LIVE DRY-RUN DEMO)');
        $this->line('Model: '.$classifier->modelName().' | Configured: '.($classifier->isConfigured() ? 'YES' : 'NO (set NVIDIA_API_KEY)'));
        $this->newLine();

        $scenarios = [
            [
                'label' => '1. Face-to-Face Only (Calamba)',
                'source_key' => 'demo_lgu',
                'source' => 'Mayor Ross Rizal / Calamba PIO',
                'external_id' => 'demo-post-calamba-f2f',
                'title' => 'Mayor Ross Rizal announces NO face-to-face classes in Calamba City tomorrow; shift to modular/online learning',
                'excerpt' => 'Due to heavy rain forecast, all public and private schools in Calamba City will shift to online and modular classes.',
            ],
            [
                'label' => '2. False Positive ("May Pasok")',
                'source_key' => 'demo_lgu',
                'source' => 'Laguna PIO',
                'external_id' => 'demo-post-may-pasok',
                'title' => 'MAY PASOK: No class suspension in Calamba City and Laguna today',
                'excerpt' => 'Classes at all levels will push through as scheduled per Laguna Provincial Information Office.',
            ],
            [
                'label' => '3. Wrong City (Cavite Only)',
                'source_key' => 'demo_news',
                'source' => 'GMA News PH',
                'external_id' => 'demo-post-cavite-only',
                'title' => 'WALANG PASOK: All classes suspended in Imus and Bacoor, Cavite due to flooding',
                'excerpt' => 'Local officials in Imus and Bacoor, Cavite suspended all classes for today.',
            ],
            [
                'label' => '4. All Classes Suspended (Laguna)',
                'source_key' => 'demo_lgu',
                'source' => 'Gov. Sol Aragones',
                'external_id' => 'demo-post-laguna-all',
                'title' => 'WALANG PASOK: Gov. Sol Aragones suspends ALL classes (in-person & online) across Laguna',
                'excerpt' => 'Province-wide suspension of all classes at all levels in Laguna due to Typhoon signal #2.',
            ],
            [
                'label' => '5. Retraction / Lifted Suspension',
                'source_key' => 'demo_lgu',
                'source' => 'DepEd Tayo Calamba City',
                'external_id' => 'demo-post-retraction',
                'title' => 'CORRECTION: Class suspension lifted — classes resume in Calamba City this afternoon',
                'excerpt' => 'Following improved weather conditions, DepEd Calamba announces that classes will resume.',
            ],
        ];

        $rows = [];
        foreach ($scenarios as $scenario) {
            $res = $classifier->classifyCandidate($scenario, dryRun: true);
            $r = $res['result'];
            $rows[] = [
                $scenario['label'],
                $r['status'] ?? ('ERROR: '.($res['error'] ?? 'failed')),
                ($r['applies_to_kayanlog'] ?? false) ? 'YES' : 'NO',
                $r['levels_scope'] ?? '-',
                ($r !== null && ($r['applies_to_kayanlog'] ?? false) && in_array($r['status'], ['all_classes_suspended', 'f2f_suspended', 'holiday'], true))
                    ? 'PUBLISH ALERT'
                    : (($r['status'] ?? '') === 'lifted' ? 'UPDATE / LIFT' : 'SKIP'),
            ];
        }

        $this->table(['Demo Scenario', 'AI Status', 'Kay-Anlog?', 'Levels / Scope', 'Action'], $rows);

        $sampleHolidayDate = $referenceDate ?? Carbon::createFromDate(now('Asia/Manila')->year, 6, 19, 'Asia/Manila')->startOfDay();
        $calambaHolidays = $holidays->upcomingOrActiveHolidays($sampleHolidayDate, lookaheadDays: 0);
        $this->newLine();
        $this->info('Calamba / Philippine Holiday Check ('.$sampleHolidayDate->toDateString().'):');
        if ($calambaHolidays === []) {
            $this->line('No official holiday on '.$sampleHolidayDate->toDateString().'.');
        } else {
            $this->table(
                ['Date', 'Holiday Name', 'Scope', 'Source'],
                array_map(static fn (array $h): array => [$h['date'], $h['name'], $h['scope'], $h['source_label']], $calambaHolidays),
            );
        }

        $this->comment('Dry-run complete: 0 advisories saved, 0 emails/push notifications sent.');

        return Command::SUCCESS;
    }

    $snapshot = $monitor->snapshot(forceRefresh: true, dryRun: $dryRun, referenceDate: $referenceDate);
    $published = (int) ($snapshot['auto_published_count'] ?? 0);
    $aiDecisions = (array) ($snapshot['ai_decisions'] ?? []);
    $holidayItems = (array) data_get($snapshot, 'holidays.items', []);

    if ($dryRun) {
        $this->info("DRY-RUN Civic safety scan complete ({$snapshot['overall_label']}). No advisories saved and no push/emails sent.");
    } else {
        $this->info("Civic safety feeds synced ({$snapshot['overall_label']}); {$published} advisory auto-published.");
    }

    if ($aiDecisions !== []) {
        $this->table(
            ['Source', 'Headline', 'AI Status', 'Kay-Anlog?', 'Cached?', 'Edited?'],
            array_map(static fn (array $d): array => [
                (string) ($d['source_key'] ?? '-'),
                mb_substr((string) ($d['title'] ?? ''), 0, 58),
                (string) ($d['status'] ?? '-'),
                ($d['applies_to_kayanlog'] ?? false) ? 'YES' : 'NO',
                ($d['cached'] ?? false) ? 'YES (0 API calls)' : 'NO',
                ($d['edited'] ?? false) ? 'YES' : 'NO',
            ], $aiDecisions),
        );
    }

    if ($holidayItems !== []) {
        $this->table(
            ['Date', 'Holiday', 'Scope', 'Source'],
            array_map(static fn (array $h): array => [$h['date'], $h['name'], $h['scope'], $h['source_label']], $holidayItems),
        );
    }

    return Command::SUCCESS;
})->purpose('Scan live weather, Taal Vog, USGS seismic, PH/Calamba holidays, and AI-verified #WalangPasok feeds');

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

Artisan::command('civic-safety:clear {--all : Also clear inactive advisories and cached AI feed analyses}', function (): int {
    $clearAll = (bool) $this->option('all');
    $query = BarangayAdvisory::query();

    if (! $clearAll) {
        $query->where('is_active', true);
    }

    $deletedAdvisories = $query->delete();
    $deletedAnalyses = $clearAll ? CivicFeedAnalysis::query()->delete() : 0;
    Cache::forget(CivicSafetyMonitor::CACHE_KEY);

    if ($clearAll) {
        $this->info("Cleared {$deletedAdvisories} advisory record(s) and {$deletedAnalyses} AI feed analysis record(s).");
    } else {
        $this->info("Cleared {$deletedAdvisories} active advisory record(s).");
    }

    return Command::SUCCESS;
})->purpose('Clear active (or all) simulated barangay safety advisories');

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
