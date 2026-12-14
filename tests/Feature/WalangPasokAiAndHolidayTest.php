<?php

namespace Tests\Feature;

use App\Models\BarangayAdvisory;
use App\Models\CivicFeedAnalysis;
use App\Support\CivicAdvisoryAutoPublisher;
use App\Support\CivicSafetyMonitor;
use App\Support\PhilippineHolidayProvider;
use App\Support\WalangPasokAiClassifier;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Mail;
use Tests\TestCase;

class WalangPasokAiAndHolidayTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();

        Cache::flush();
        config([
            'services.nvidia.key' => 'nvapi-test-key',
            'services.nvidia.base_url' => 'https://integrate.api.nvidia.com/v1',
            'services.nvidia.text_model' => 'nvidia/nemotron-3.5-lightning-30b-a3b',
            'civic_safety.ai_classification_enabled' => true,
            'civic_safety.holidays_enabled' => true,
            'civic_safety.live_fetch' => true,
        ]);
    }

    public function test_duplicate_post_uses_cached_analysis_and_edited_retraction_updates_existing_advisory(): void
    {
        Mail::fake();

        Http::fakeSequence('https://integrate.api.nvidia.com/*')
            ->push([
                'choices' => [[
                    'message' => [
                        'content' => json_encode([
                            'status' => 'all_classes_suspended',
                            'applies_to_kayanlog' => true,
                            'effective_date' => '2026-12-15',
                            'location_covered' => 'Calamba City, Laguna',
                            'levels_scope' => 'All Levels (Public & Private)',
                            'reason' => 'Mayor Ross Rizal suspended all classes in Calamba City due to heavy rainfall.',
                        ]),
                    ],
                ]],
            ], 200)
            ->push([
                'choices' => [[
                    'message' => [
                        'content' => json_encode([
                            'status' => 'lifted',
                            'applies_to_kayanlog' => true,
                            'effective_date' => '2026-12-15',
                            'location_covered' => 'Calamba City, Laguna',
                            'levels_scope' => 'All Levels (Public & Private)',
                            'reason' => 'Calamba LGU issued a correction: classes will resume today (May Pasok).',
                        ]),
                    ],
                ]],
            ], 200);

        $classifier = app(WalangPasokAiClassifier::class);
        $publisher = app(CivicAdvisoryAutoPublisher::class);

        $candidate = [
            'source_key' => 'news_lgu',
            'source' => 'Calamba PIO',
            'url' => 'https://news.example.com/calamba-advisory-1',
            'title' => 'WALANG PASOK: All classes suspended in Calamba City tomorrow',
            'excerpt' => 'Mayor Ross Rizal suspends all classes across Calamba City.',
        ];

        // 1st run: calls NVIDIA Nemotron once and stores CivicFeedAnalysis
        $first = $classifier->classifyCandidate($candidate);
        $this->assertFalse($first['cached']);
        $this->assertFalse($first['edited']);
        $this->assertSame(CivicFeedAnalysis::STATUS_ALL_CLASSES_SUSPENDED, $first['analysis']->status);

        // Publish linked advisory
        $published = $publisher->syncFromSnapshot([
            'suggested_alerts' => [[
                'key' => 'news_suspension',
                'fingerprint_seed' => $candidate['url'],
                'title' => 'WALANG PASOK (2026-12-15): All Classes Suspended (Calamba / Laguna)',
                'category' => BarangayAdvisory::CATEGORY_CLASS_SUSPENSION,
                'severity' => BarangayAdvisory::SEVERITY_DANGER,
                'affected_scope' => 'All Levels · Calamba City / Brgy. Kay-Anlog',
                'source_label' => 'AI-Verified · Calamba PIO',
                'source_url' => $candidate['url'],
                'message' => $first['result']['reason'],
                'analysis_id' => $first['analysis']->id,
            ]],
        ], sendEmails: false);

        $this->assertSame(1, $published);
        $first['analysis']->refresh();
        $advisoryId = $first['analysis']->barangay_advisory_id;
        $this->assertNotNull($advisoryId);

        // 2nd run with IDENTICAL content: must reuse cached record with ZERO new NVIDIA calls
        $duplicate = $classifier->classifyCandidate($candidate);
        $this->assertTrue($duplicate['cached']);
        $this->assertFalse($duplicate['edited']);
        Http::assertSentCount(1);

        // 3rd run with EDITED content on the same URL (retraction -> "May Pasok"): re-calls NVIDIA & lifts advisory
        $editedCandidate = $candidate;
        $editedCandidate['title'] = 'CORRECTION — MAY PASOK: Suspension lifted in Calamba City';
        $editedCandidate['excerpt'] = 'Classes resume at all levels in Calamba City.';

        $edited = $classifier->classifyCandidate($editedCandidate);
        $this->assertFalse($edited['cached']);
        $this->assertTrue($edited['edited']);
        $this->assertSame(CivicFeedAnalysis::STATUS_LIFTED, $edited['analysis']->status);
        Http::assertSentCount(2);

        $publisher->syncFromSnapshot([
            'suggested_alerts' => [],
            'retraction_updates' => [[
                'advisory_id' => $advisoryId,
                'analysis_id' => $edited['analysis']->id,
                'title' => $editedCandidate['title'],
                'reason' => $edited['result']['reason'],
                'source_url' => $editedCandidate['url'],
            ]],
        ], sendEmails: false);

        $advisory = BarangayAdvisory::query()->findOrFail($advisoryId);
        $this->assertFalse($advisory->is_active);
        $this->assertStringContainsString('LIFTED / MAY PASOK', $advisory->title);
        $this->assertSame(1, BarangayAdvisory::query()->count());
    }

    public function test_ai_distinguishes_f2f_only_rejects_wrong_city_and_may_pasok_and_handles_rate_limit(): void
    {
        Mail::fake();

        $pubDate = now('UTC')->subHour()->toRfc2822String();
        $rss = <<<XML
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0"><channel><title>LGU Feed</title>
<item>
    <title>MAY PASOK: No class suspension in Calamba City today</title>
    <link>https://news.example.com/may-pasok</link>
    <pubDate>{$pubDate}</pubDate>
</item>
<item>
    <title>WALANG PASOK: Cavite suspends classes in Imus and Bacoor</title>
    <link>https://news.example.com/cavite-only</link>
    <pubDate>{$pubDate}</pubDate>
</item>
<item>
    <title>Mayor Ross Rizal suspends face-to-face classes in Calamba City; shift to modular learning</title>
    <link>https://news.example.com/calamba-f2f</link>
    <pubDate>{$pubDate}</pubDate>
</item>
</channel></rss>
XML;

        Http::fake([
            'https://api.open-meteo.com/*' => Http::response(['current' => ['temperature_2m' => 28, 'relative_humidity_2m' => 70, 'apparent_temperature' => 30, 'precipitation' => 0, 'rain' => 0, 'weather_code' => 1, 'wind_speed_10m' => 10, 'wind_gusts_10m' => 15], 'daily' => ['apparent_temperature_max' => [31], 'precipitation_probability_max' => [10], 'precipitation_sum' => [0]]]),
            'https://air-quality-api.open-meteo.com/*' => Http::response(['current' => ['us_aqi' => 25, 'pm2_5' => 5.0, 'pm10' => 8.0, 'sulphur_dioxide' => 4.0]]),
            'https://earthquake.usgs.gov/*' => Http::response(['features' => []]),
            'https://news.google.com/*' => Http::response($rss, 200, ['Content-Type' => 'application/rss+xml']),
            'https://www.bing.com/*' => Http::response('<?xml version="1.0"?><rss version="2.0"><channel></channel></rss>', 200, ['Content-Type' => 'application/rss+xml']),
            'https://date.nager.at/*' => Http::response([], 200),
            'https://integrate.api.nvidia.com/*' => Http::sequence()
                ->push(['choices' => [['message' => ['content' => json_encode(['status' => 'lifted', 'applies_to_kayanlog' => true, 'effective_date' => '2026-12-14', 'location_covered' => 'Calamba City', 'levels_scope' => 'All Levels', 'reason' => 'No suspension; classes push through.'])]]]], 200)
                ->push(['choices' => [['message' => ['content' => json_encode(['status' => 'f2f_suspended', 'applies_to_kayanlog' => true, 'effective_date' => '2026-12-15', 'location_covered' => 'Calamba City', 'levels_scope' => 'Public & Private (All Levels)', 'reason' => 'Only face-to-face classes are suspended; shift to modular learning.'])]]]], 200),
        ]);

        // Dry-run mode must NOT publish advisories or send emails
        $drySnapshot = app(CivicSafetyMonitor::class)->snapshot(forceRefresh: true, dryRun: true, referenceDate: Carbon::parse('2026-12-14', 'Asia/Manila'));
        $this->assertTrue($drySnapshot['suspension_news']['detected']);
        $this->assertCount(1, $drySnapshot['suspension_news']['items']);
        $this->assertSame('f2f_suspended', $drySnapshot['suspension_news']['items'][0]['ai_status']);
        $this->assertStringContainsString('NO FACE-TO-FACE CLASSES', $drySnapshot['suggested_alerts'][0]['title']);
        $this->assertSame(0, BarangayAdvisory::query()->count());
    }

    public function test_walang_pasok_classifier_handles_nvidia_rate_limit_gracefully(): void
    {
        Http::fake([
            'https://integrate.api.nvidia.com/*' => Http::response(['detail' => 'Too Many Requests'], 429),
        ]);

        $limited = app(WalangPasokAiClassifier::class)->classifyCandidate([
            'source_key' => 'rate_limit_test',
            'title' => 'WALANG PASOK: Rate limit check in Calamba',
        ], dryRun: true);

        $this->assertTrue($limited['rate_limited']);
        $this->assertNull($limited['result']);
    }

    public function test_holiday_provider_detects_calamba_local_holiday_and_ph_national_holidays(): void
    {
        Http::fake([
            'https://date.nager.at/api/v3/PublicHolidays/2026/PH' => Http::response([
                ['date' => '2026-06-12', 'localName' => 'Araw ng Kalayaan', 'name' => 'Independence Day'],
                ['date' => '2026-12-25', 'localName' => 'Araw ng Pasko', 'name' => 'Christmas Day'],
            ], 200),
        ]);

        $provider = app(PhilippineHolidayProvider::class);

        // June 19: Dr. Jose Rizal Birth Anniversary (Calamba / Laguna Local Holiday!)
        $june19 = $provider->upcomingOrActiveHolidays(Carbon::parse('2026-06-19', 'Asia/Manila'), lookaheadDays: 0);
        $this->assertCount(1, $june19);
        $this->assertTrue($june19[0]['is_local_calamba']);
        $this->assertStringContainsString('Rizal', $june19[0]['name']);

        // Dec 24 lookahead 1 day: detects Dec 25 Christmas Day in advance
        $dec24 = $provider->upcomingOrActiveHolidays(Carbon::parse('2026-12-24', 'Asia/Manila'), lookaheadDays: 1);
        $this->assertCount(1, $dec24);
        $this->assertSame('2026-12-25', $dec24[0]['date']);
        $this->assertSame('Christmas Day', $dec24[0]['name']);
    }
}
