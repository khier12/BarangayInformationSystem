<?php

namespace Tests\Feature;

use App\Mail\BarangayAdvisoryMail;
use App\Models\BarangayAdvisory;
use App\Models\MobileApiToken;
use App\Models\Resident;
use App\Models\User;
use App\Support\CivicSafetyMonitor;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Mail;
use Tests\TestCase;

class CivicSafetyAdvisoryTest extends TestCase
{
    use RefreshDatabase;

    public function test_civic_safety_monitor_aggregates_live_apis_and_auto_publishes_without_admin(): void
    {
        Mail::fake();
        config(['civic_safety.live_fetch' => true]);
        Cache::forget(CivicSafetyMonitor::CACHE_KEY);

        $pubDate = now('UTC')->subHours(2)->toRfc2822String();
        $rss = <<<XML
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0"><channel><title>Google News</title>
<item>
    <title>WALANG PASOK: Class suspension in Calamba, Laguna due to extreme heat - GMA News</title>
    <link>https://news.example.com/calamba-walang-pasok</link>
    <source>GMA News</source>
    <pubDate>{$pubDate}</pubDate>
</item>
</channel></rss>
XML;

        Http::fake([
            'https://api.open-meteo.com/*' => Http::response([
                'current' => [
                    'temperature_2m' => 36.2,
                    'relative_humidity_2m' => 64,
                    'apparent_temperature' => 43.1,
                    'precipitation' => 0.0,
                    'rain' => 0.0,
                    'weather_code' => 1,
                    'wind_speed_10m' => 12.0,
                    'wind_gusts_10m' => 24.0,
                ],
                'daily' => [
                    'apparent_temperature_max' => [44.2],
                    'precipitation_probability_max' => [15],
                    'precipitation_sum' => [0.0],
                ],
            ]),
            'https://air-quality-api.open-meteo.com/*' => Http::response([
                'current' => [
                    'us_aqi' => 165,
                    'pm2_5' => 62.4,
                    'pm10' => 94.0,
                    'sulphur_dioxide' => 380.0,
                ],
            ]),
            'https://earthquake.usgs.gov/*' => Http::response([
                'features' => [[
                    'properties' => [
                        'mag' => 4.6,
                        'place' => '8 km SW of Taal, Philippines',
                        'time' => now('UTC')->subHours(2)->getTimestampMs(),
                        'url' => 'https://earthquake.usgs.gov/earthquakes/eventpage/test-eq-1',
                    ],
                    'geometry' => [
                        'coordinates' => [120.99, 14.01, 10.0],
                    ],
                ]],
            ]),
            'https://news.google.com/*' => Http::response($rss, 200, ['Content-Type' => 'application/rss+xml']),
            'https://www.bing.com/*' => Http::response('<?xml version="1.0"?><rss version="2.0"><channel></channel></rss>', 200, ['Content-Type' => 'application/rss+xml']),
        ]);

        $snapshot = app(CivicSafetyMonitor::class)->snapshot(forceRefresh: true);

        $this->assertTrue($snapshot['live']);
        $this->assertTrue($snapshot['auto_publish_enabled']);
        $this->assertSame('danger', $snapshot['overall_level']);
        $this->assertSame('Danger', $snapshot['weather']['heat_category']);
        $this->assertSame(44.2, $snapshot['weather']['peak_heat_index_c']);
        $this->assertSame('danger', $snapshot['air_quality']['level']);
        $this->assertSame(165, $snapshot['air_quality']['us_aqi']);
        $this->assertSame(4.6, $snapshot['earthquakes']['latest']['magnitude']);
        $this->assertTrue($snapshot['suspension_news']['detected']);

        $keys = array_column($snapshot['suggested_alerts'], 'key');
        $this->assertContains('news_suspension', $keys);
        $this->assertContains('heat_danger', $keys);
        $this->assertContains('taal_vog', $keys);
        $this->assertContains('earthquake', $keys);

        // Zero-touch auto-publisher persisted all 4 detected alerts automatically without admin intervention
        $this->assertSame(4, BarangayAdvisory::query()->where('is_auto_suggested', true)->whereNull('published_by')->count());
    }

    public function test_auto_detection_emails_all_residents_filters_non_local_deduplicates_and_exposes_on_web_and_api(): void
    {
        Mail::fake();
        config([
            'civic_safety.live_fetch' => true,
            'civic_safety.auto_publish' => true,
            'civic_safety.auto_email_blast' => true,
        ]);
        Cache::forget(CivicSafetyMonitor::CACHE_KEY);

        $staff = User::factory()->create(['role' => 'staff', 'email' => 'staff.only@example.com']);
        $resident = Resident::factory()->create();
        $verifiedResident = User::factory()->create([
            'role' => 'resident',
            'resident_id' => $resident->id,
            'email' => 'verified.parent@example.com',
        ]);
        // Unverified resident account must ALSO receive automated emergency / #WalangPasok emails
        User::factory()->create([
            'role' => 'resident',
            'resident_id' => null,
            'email' => 'unverified.student@example.com',
        ]);

        $pubDate = now('UTC')->subHour()->toRfc2822String();
        $bingRss = <<<XML
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0"><channel><title>Bing News</title>
<item>
    <title>WALANG PASOK: Class suspension in Cavite today</title>
    <description>Classes suspended in Imus and Bacoor, Cavite due to heavy rains.</description>
    <link>https://news.example.com/cavite-only</link>
    <pubDate>{$pubDate}</pubDate>
</item>
<item>
    <title>#WalangPasok: Class suspensions announced for today</title>
    <description>City Government of Calamba, Laguna suspends face-to-face classes across all levels.</description>
    <link>https://news.example.com/calamba-suspension-123</link>
    <pubDate>{$pubDate}</pubDate>
</item>
</channel></rss>
XML;

        Http::fake([
            'https://api.open-meteo.com/*' => Http::response([
                'current' => [
                    'temperature_2m' => 28.0,
                    'relative_humidity_2m' => 70,
                    'apparent_temperature' => 30.0,
                    'precipitation' => 0.0,
                    'rain' => 0.0,
                    'weather_code' => 1,
                    'wind_speed_10m' => 8.0,
                    'wind_gusts_10m' => 14.0,
                ],
                'daily' => [
                    'apparent_temperature_max' => [31.0],
                    'precipitation_probability_max' => [20],
                    'precipitation_sum' => [0.0],
                ],
            ]),
            'https://air-quality-api.open-meteo.com/*' => Http::response([
                'current' => ['us_aqi' => 35, 'pm2_5' => 7.0, 'pm10' => 14.0, 'sulphur_dioxide' => 5.0],
            ]),
            'https://earthquake.usgs.gov/*' => Http::response(['features' => []]),
            'https://news.google.com/*' => Http::response('<?xml version="1.0"?><rss version="2.0"><channel></channel></rss>', 200),
            'https://www.bing.com/*' => Http::response($bingRss, 200, ['Content-Type' => 'application/rss+xml']),
        ]);

        // Public API call triggers zero-touch detection and IMMEDIATELY includes the newly auto-published advisory
        $response = $this->getJson('/api/v1/civic-safety')->assertOk();

        $response
            ->assertJsonCount(1, 'advisories')
            ->assertJsonPath('advisories.0.is_auto_suggested', true)
            ->assertJsonPath('advisories.0.category', BarangayAdvisory::CATEGORY_CLASS_SUSPENSION)
            ->assertJsonPath('advisories.0.source_url', 'https://news.example.com/calamba-suspension-123');

        $advisory = BarangayAdvisory::query()->sole();
        $this->assertTrue($advisory->is_auto_suggested);
        $this->assertNull($advisory->published_by);
        $this->assertNotEmpty($advisory->fingerprint);
        $this->assertSame(2, $advisory->emails_sent_count);
        $this->assertStringContainsString('Calamba', $advisory->message);
        $this->assertStringNotContainsString('Cavite', $advisory->message);

        // Both verified and unverified residents receive the email; staff does not
        Mail::assertSent(BarangayAdvisoryMail::class, fn (BarangayAdvisoryMail $mail): bool => $mail->hasTo('verified.parent@example.com'));
        Mail::assertSent(BarangayAdvisoryMail::class, fn (BarangayAdvisoryMail $mail): bool => $mail->hasTo('unverified.student@example.com'));
        Mail::assertNotSent(BarangayAdvisoryMail::class, fn (BarangayAdvisoryMail $mail): bool => $mail->hasTo('staff.only@example.com'));

        // Visible on public homepage, resident dashboard, and mobile dashboard API
        $this->get(route('home'))
            ->assertOk()
            ->assertSeeText('Auto-Detected')
            ->assertSeeText('WALANG PASOK: Calamba / Laguna Class Suspension Alert');

        $this->actingAs($verifiedResident)
            ->get(route('account'))
            ->assertOk()
            ->assertSeeText('WALANG PASOK: Calamba / Laguna Class Suspension Alert');

        $token = MobileApiToken::issueFor($verifiedResident, 'Android Test')['plainTextToken'];
        $this->withToken($token)
            ->getJson('/api/v1/dashboard')
            ->assertOk()
            ->assertJsonPath('advisories.0.title', 'WALANG PASOK: Calamba / Laguna Class Suspension Alert')
            ->assertJsonPath('advisories.0.is_auto_suggested', true)
            ->assertJsonPath('civic_safety.location', 'Barangay Kay-Anlog, Calamba City');

        // Re-scanning does NOT duplicate the advisory
        app(CivicSafetyMonitor::class)->snapshot(forceRefresh: true);
        $this->assertSame(1, BarangayAdvisory::query()->count());

        // Auto-expiry hides expired advisories cleanly without any manual archiving
        $advisory->update(['expires_at' => now()->subMinute()]);
        $this->getJson('/api/v1/civic-safety')
            ->assertOk()
            ->assertJsonCount(0, 'advisories');

        // Staff dashboard has no management page links and /advisories does not exist
        $this->actingAs($staff)
            ->get('/advisories')
            ->assertNotFound();

        $this->actingAs($staff)
            ->get(route('dashboard'))
            ->assertOk()
            ->assertDontSeeText('Manage advisories')
            ->assertDontSeeText('Publish advisory');
    }

    public function test_facebook_graph_api_auto_detects_walang_pasok_page_post(): void
    {
        Mail::fake();
        config([
            'civic_safety.live_fetch' => true,
            'civic_safety.auto_publish' => true,
            'civic_safety.auto_email_blast' => false,
            'civic_safety.facebook.page_id' => '987654321',
            'civic_safety.facebook.access_token' => 'fake-page-token',
        ]);
        Cache::forget(CivicSafetyMonitor::CACHE_KEY);

        Http::fake([
            'https://api.open-meteo.com/*' => Http::response([
                'current' => ['temperature_2m' => 27.0, 'relative_humidity_2m' => 70, 'apparent_temperature' => 29.0, 'precipitation' => 0.0, 'rain' => 0.0, 'weather_code' => 1, 'wind_speed_10m' => 6.0, 'wind_gusts_10m' => 10.0],
                'daily' => ['apparent_temperature_max' => [30.0], 'precipitation_probability_max' => [10], 'precipitation_sum' => [0.0]],
            ]),
            'https://air-quality-api.open-meteo.com/*' => Http::response([
                'current' => ['us_aqi' => 30, 'pm2_5' => 5.0, 'pm10' => 10.0, 'sulphur_dioxide' => 4.0],
            ]),
            'https://earthquake.usgs.gov/*' => Http::response(['features' => []]),
            'https://news.google.com/*' => Http::response('<?xml version="1.0"?><rss version="2.0"><channel></channel></rss>', 200),
            'https://www.bing.com/*' => Http::response('<?xml version="1.0"?><rss version="2.0"><channel></channel></rss>', 200),
            'https://graph.facebook.com/*' => Http::response([
                'data' => [[
                    'id' => '987654321_111',
                    'message' => "#WalangPasok: Classes are suspended across all levels in Calamba City today due to monsoon rains.\nStay safe everyone!",
                    'created_time' => now('UTC')->subMinutes(30)->toIso8601String(),
                    'permalink_url' => 'https://www.facebook.com/PIOCalamba/posts/111',
                ]],
            ]),
        ]);

        $snapshot = app(CivicSafetyMonitor::class)->snapshot(forceRefresh: true);

        $this->assertContains('Official Facebook Page Graph API', $snapshot['monitored_sources']);
        $this->assertTrue($snapshot['suspension_news']['detected']);

        $advisory = BarangayAdvisory::query()->sole();
        $this->assertTrue($advisory->is_auto_suggested);
        $this->assertStringContainsString('Official Facebook Page', (string) $advisory->source_label);
        $this->assertSame('https://www.facebook.com/PIOCalamba/posts/111', $advisory->source_url);
    }

    public function test_artisan_simulate_command_auto_publishes_and_optionally_emails_all_residents(): void
    {
        Mail::fake();
        User::factory()->create(['role' => 'resident', 'email' => 'cli.resident@example.com']);

        $this->artisan('civic-safety:simulate', [
            'scenario' => 'social_suspension',
            '--email' => true,
        ])->assertSuccessful();

        $advisory = BarangayAdvisory::query()->sole();
        $this->assertTrue($advisory->is_auto_suggested);
        $this->assertNull($advisory->published_by);
        Mail::assertSent(BarangayAdvisoryMail::class, fn (BarangayAdvisoryMail $mail): bool => $mail->hasTo('cli.resident@example.com'));
    }

    public function test_taal_volcano_routine_alert_level_1_bulletin_is_ignored(): void
    {
        Mail::fake();
        config([
            'civic_safety.live_fetch' => true,
            'civic_safety.auto_publish' => true,
            'civic_safety.auto_email_blast' => true,
        ]);
        Cache::forget(CivicSafetyMonitor::CACHE_KEY);

        User::factory()->create(['role' => 'resident', 'email' => 'taal.resident@example.com']);
        $pubDate = now('UTC')->subMinutes(40)->toRfc2822String();

        $routineLevel1Rss = <<<XML
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0"><channel><title>Google News</title>
<item>
    <title>PHIVOLCS: Taal Volcano remains at Alert Level 1 with low-level unrest</title>
    <link>https://news.example.com/taal-level-1-routine</link>
    <source>GMA News</source>
    <pubDate>{$pubDate}</pubDate>
</item>
</channel></rss>
XML;

        $calmWeather = [
            'current' => ['temperature_2m' => 27.0, 'relative_humidity_2m' => 70, 'apparent_temperature' => 29.0, 'precipitation' => 0.0, 'rain' => 0.0, 'weather_code' => 1, 'wind_speed_10m' => 6.0, 'wind_gusts_10m' => 10.0],
            'daily' => ['apparent_temperature_max' => [30.0], 'precipitation_probability_max' => [10], 'precipitation_sum' => [0.0]],
        ];
        $calmAir = ['current' => ['us_aqi' => 32, 'pm2_5' => 6.0, 'pm10' => 12.0, 'sulphur_dioxide' => 4.0]];

        Http::fake([
            'https://api.open-meteo.com/*' => Http::response($calmWeather),
            'https://air-quality-api.open-meteo.com/*' => Http::response($calmAir),
            'https://earthquake.usgs.gov/*' => Http::response(['features' => []]),
            'https://news.google.com/*' => Http::response($routineLevel1Rss, 200, ['Content-Type' => 'application/rss+xml']),
            'https://www.bing.com/*' => Http::response('<?xml version="1.0"?><rss version="2.0"><channel></channel></rss>', 200),
        ]);

        $calmSnapshot = app(CivicSafetyMonitor::class)->snapshot(forceRefresh: true);
        $this->assertFalse($calmSnapshot['taal_volcano']['detected']);
        $this->assertSame('ok', $calmSnapshot['overall_level']);
        $this->assertSame(0, BarangayAdvisory::query()->count());
        Mail::assertNothingSent();
    }

    public function test_taal_volcano_eruption_triggers_urgent_alert_and_emails_residents(): void
    {
        Mail::fake();
        config([
            'civic_safety.live_fetch' => true,
            'civic_safety.auto_publish' => true,
            'civic_safety.auto_email_blast' => true,
        ]);
        Cache::forget(CivicSafetyMonitor::CACHE_KEY);

        User::factory()->create(['role' => 'resident', 'email' => 'taal.resident@example.com']);
        $pubDate = now('UTC')->subMinutes(40)->toRfc2822String();

        $eruptionRss = <<<XML
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0"><channel><title>Google News</title>
<item>
    <title>PHIVOLCS raises Taal Volcano to Alert Level 3 after phreatomagmatic eruption</title>
    <description>Heavy ashfall reported toward Batangas and Laguna; residents advised to prepare N95 masks.</description>
    <link>https://news.example.com/taal-alert-level-3-eruption</link>
    <source>ABS-CBN News</source>
    <pubDate>{$pubDate}</pubDate>
</item>
</channel></rss>
XML;

        $calmWeather = [
            'current' => ['temperature_2m' => 27.0, 'relative_humidity_2m' => 70, 'apparent_temperature' => 29.0, 'precipitation' => 0.0, 'rain' => 0.0, 'weather_code' => 1, 'wind_speed_10m' => 6.0, 'wind_gusts_10m' => 10.0],
            'daily' => ['apparent_temperature_max' => [30.0], 'precipitation_probability_max' => [10], 'precipitation_sum' => [0.0]],
        ];
        $calmAir = ['current' => ['us_aqi' => 32, 'pm2_5' => 6.0, 'pm10' => 12.0, 'sulphur_dioxide' => 4.0]];

        Http::fake([
            'https://api.open-meteo.com/*' => Http::response($calmWeather),
            'https://air-quality-api.open-meteo.com/*' => Http::response($calmAir),
            'https://earthquake.usgs.gov/*' => Http::response(['features' => []]),
            'https://news.google.com/*Taal*' => Http::response($eruptionRss, 200, ['Content-Type' => 'application/rss+xml']),
            'https://news.google.com/*' => Http::response('<?xml version="1.0"?><rss version="2.0"><channel></channel></rss>', 200),
            'https://www.bing.com/*' => Http::response('<?xml version="1.0"?><rss version="2.0"><channel></channel></rss>', 200),
        ]);

        $eruptionSnapshot = app(CivicSafetyMonitor::class)->snapshot(forceRefresh: true);
        $this->assertTrue($eruptionSnapshot['taal_volcano']['detected']);
        $this->assertSame('danger', $eruptionSnapshot['overall_level']);

        $advisory = BarangayAdvisory::query()->sole();
        $this->assertSame(BarangayAdvisory::CATEGORY_TAAL_VOG, $advisory->category);
        $this->assertSame(BarangayAdvisory::SEVERITY_DANGER, $advisory->severity);
        $this->assertStringContainsString('Taal Volcano Eruption', $advisory->title);
        $this->assertSame('https://news.example.com/taal-alert-level-3-eruption', $advisory->source_url);
        Mail::assertSent(BarangayAdvisoryMail::class, fn (BarangayAdvisoryMail $mail): bool => $mail->hasTo('taal.resident@example.com'));
    }

    public function test_gov_sol_aragones_laguna_suspension_and_cron_sync_endpoint_enforce_secret(): void
    {
        Mail::fake();
        config([
            'civic_safety.live_fetch' => true,
            'civic_safety.auto_publish' => true,
            'civic_safety.auto_email_blast' => false,
            'civic_safety.sync_secret' => '',
        ]);
        Cache::forget(CivicSafetyMonitor::CACHE_KEY);

        // Unconfigured secret returns 503 safely
        $this->getJson('/api/v1/civic-safety/sync')->assertStatus(503);

        config(['civic_safety.sync_secret' => 'test-cron-secret-999']);

        // Missing or wrong secret returns 403
        $this->getJson('/api/v1/civic-safety/sync')->assertForbidden();
        $this->getJson('/api/v1/civic-safety/sync?secret=wrong')->assertForbidden();

        $pubDate = now('UTC')->subMinutes(20)->toRfc2822String();
        $govRss = <<<XML
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0"><channel><title>Google News</title>
<item>
    <title>Gov. Sol Aragones suspends classes across Laguna due to inclement weather</title>
    <description>Walang pasok in all levels across Laguna including Calamba City.</description>
    <link>https://news.example.com/gov-sol-aragones-laguna-walang-pasok</link>
    <source>Inquirer.net</source>
    <pubDate>{$pubDate}</pubDate>
</item>
</channel></rss>
XML;

        Http::fake([
            'https://api.open-meteo.com/*' => Http::response([
                'current' => ['temperature_2m' => 27.0, 'relative_humidity_2m' => 70, 'apparent_temperature' => 29.0, 'precipitation' => 0.0, 'rain' => 0.0, 'weather_code' => 1, 'wind_speed_10m' => 6.0, 'wind_gusts_10m' => 10.0],
                'daily' => ['apparent_temperature_max' => [30.0], 'precipitation_probability_max' => [10], 'precipitation_sum' => [0.0]],
            ]),
            'https://air-quality-api.open-meteo.com/*' => Http::response([
                'current' => ['us_aqi' => 30, 'pm2_5' => 5.0, 'pm10' => 10.0, 'sulphur_dioxide' => 4.0],
            ]),
            'https://earthquake.usgs.gov/*' => Http::response(['features' => []]),
            'https://news.google.com/*Taal*' => Http::response('<?xml version="1.0"?><rss version="2.0"><channel></channel></rss>', 200),
            'https://news.google.com/*' => Http::response($govRss, 200, ['Content-Type' => 'application/rss+xml']),
            'https://www.bing.com/*' => Http::response('<?xml version="1.0"?><rss version="2.0"><channel></channel></rss>', 200),
        ]);

        // Valid X-Sync-Secret triggers live refresh & auto-publishes Gov. Sol Aragones announcement
        $this->withHeaders(['X-Sync-Secret' => 'test-cron-secret-999'])
            ->postJson('/api/v1/civic-safety/sync')
            ->assertOk()
            ->assertJsonPath('status', 'ok')
            ->assertJsonPath('auto_published_count', 1)
            ->assertJsonPath('active_advisories', 1);

        $advisory = BarangayAdvisory::query()->sole();
        $this->assertStringContainsString('Sol Aragones', $advisory->message);
    }
}
