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

    public function test_civic_safety_monitor_aggregates_live_apis_and_generates_auto_suggestions(): void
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

    public function test_zero_touch_auto_publisher_detects_bing_description_filters_non_local_and_deduplicates(): void
    {
        Mail::fake();
        config([
            'civic_safety.live_fetch' => true,
            'civic_safety.auto_publish' => true,
            'civic_safety.auto_email_blast' => true,
        ]);
        Cache::forget(CivicSafetyMonitor::CACHE_KEY);

        $resident = Resident::factory()->create();
        User::factory()->create([
            'role' => 'resident',
            'resident_id' => $resident->id,
            'email' => 'auto.parent@example.com',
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
        $this->assertStringContainsString('Calamba', $advisory->message);
        $this->assertStringNotContainsString('Cavite', $advisory->message);

        Mail::assertSent(BarangayAdvisoryMail::class, fn (BarangayAdvisoryMail $mail): bool => $mail->hasTo('auto.parent@example.com'));

        // Homepage shows Auto-Detected badge
        $this->get(route('home'))
            ->assertOk()
            ->assertSeeText('Auto-Detected')
            ->assertSeeText('WALANG PASOK: Calamba / Laguna Class Suspension Alert');

        // Re-scanning does NOT duplicate the advisory
        app(CivicSafetyMonitor::class)->snapshot(forceRefresh: true);
        $this->assertSame(1, BarangayAdvisory::query()->count());

        // Archiving by staff is respected — subsequent scans will NOT re-publish the same fingerprint
        $advisory->update(['is_active' => false]);
        app(CivicSafetyMonitor::class)->snapshot(forceRefresh: true);
        $this->assertSame(1, BarangayAdvisory::query()->count());
        $this->assertFalse($advisory->fresh()->is_active);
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

    public function test_staff_can_simulate_auto_detection_pipeline_for_live_demo(): void
    {
        Mail::fake();
        $staff = User::factory()->create(['role' => 'staff']);

        $this->actingAs($staff)
            ->post(route('advisories.simulate'), [
                'scenario' => 'social_suspension',
            ])
            ->assertRedirect(route('advisories.index'))
            ->assertSessionHas('success');

        $advisory = BarangayAdvisory::query()->sole();
        $this->assertTrue($advisory->is_auto_suggested);
        $this->assertTrue($advisory->is_active);
        $this->assertNull($advisory->published_by);
        $this->assertSame(BarangayAdvisory::CATEGORY_CLASS_SUSPENSION, $advisory->category);
        Mail::assertNothingSent();
    }

    public function test_staff_publishes_advisory_emails_verified_residents_and_exposes_on_web_and_api(): void
    {
        Mail::fake();

        $staff = User::factory()->create(['role' => 'staff']);
        $resident = Resident::factory()->create();
        $residentUser = User::factory()->create([
            'role' => 'resident',
            'resident_id' => $resident->id,
            'email' => 'parent.resident@example.com',
        ]);

        // Residents are redirected away from staff advisories management
        $this->actingAs($residentUser)
            ->get(route('advisories.index'))
            ->assertRedirect(route('account'));

        // Staff can load the Safety & Advisories workspace page cleanly
        $this->actingAs($staff)
            ->get(route('advisories.index'))
            ->assertOk()
            ->assertSeeText('Civic Safety & Advisories')
            ->assertSeeText('Zero-Touch Auto-Detection')
            ->assertSeeText('Test Auto-Detection Pipeline');

        // Staff publishes optional custom advisory with email blast
        $this->actingAs($staff)
            ->post(route('advisories.store'), [
                'title' => 'WALANG PASOK: Extreme Heat Shift to Modular',
                'category' => BarangayAdvisory::CATEGORY_CLASS_SUSPENSION,
                'severity' => BarangayAdvisory::SEVERITY_DANGER,
                'message' => 'Classes across all levels in Barangay Kay-Anlog are shifted to modular learning today.',
                'affected_scope' => 'All Levels · Brgy. Kay-Anlog',
                'source_label' => 'Calamba City LGU',
                'duration_hours' => 18,
                'send_email_blast' => '1',
            ])
            ->assertRedirect(route('advisories.index'))
            ->assertSessionHas('success');

        $advisory = BarangayAdvisory::query()->sole();
        $this->assertTrue($advisory->is_active);
        $this->assertSame(1, $advisory->emails_sent_count);

        Mail::assertSent(BarangayAdvisoryMail::class, fn (BarangayAdvisoryMail $mail): bool => $mail->hasTo('parent.resident@example.com')
            && str_contains($mail->title, 'WALANG PASOK'));

        // Visible on public homepage & resident dashboard
        $this->get(route('home'))
            ->assertOk()
            ->assertSeeText('WALANG PASOK: Extreme Heat Shift to Modular');

        $this->actingAs($residentUser)
            ->get(route('account'))
            ->assertOk()
            ->assertSeeText('WALANG PASOK: Extreme Heat Shift to Modular');

        // Exposed on public civic-safety API and authenticated mobile dashboard API
        $this->getJson('/api/v1/civic-safety')
            ->assertOk()
            ->assertJsonPath('advisories.0.title', 'WALANG PASOK: Extreme Heat Shift to Modular');

        $token = MobileApiToken::issueFor($residentUser, 'Android Test')['plainTextToken'];
        $this->withToken($token)
            ->getJson('/api/v1/dashboard')
            ->assertOk()
            ->assertJsonPath('advisories.0.title', 'WALANG PASOK: Extreme Heat Shift to Modular')
            ->assertJsonPath('civic_safety.location', 'Barangay Kay-Anlog, Calamba City');

        // Archiving hides it from active advisories
        $this->actingAs($staff)
            ->patch(route('advisories.toggle', $advisory))
            ->assertRedirect(route('advisories.index'));

        $this->assertFalse($advisory->fresh()->is_active);
        $this->getJson('/api/v1/civic-safety')
            ->assertOk()
            ->assertJsonCount(0, 'advisories');
    }
}
