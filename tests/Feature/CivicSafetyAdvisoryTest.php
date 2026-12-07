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
        config(['civic_safety.live_fetch' => true]);
        Cache::forget(CivicSafetyMonitor::CACHE_KEY);

        $rss = <<<'XML'
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0"><channel><title>Google News</title>
<item>
    <title>WALANG PASOK: Class suspension in Calamba, Laguna due to extreme heat - GMA News</title>
    <link>https://news.example.com/calamba-walang-pasok</link>
    <source>GMA News</source>
    <pubDate>Mon, 07 Dec 2026 06:00:00 GMT</pubDate>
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
        ]);

        $snapshot = app(CivicSafetyMonitor::class)->snapshot(forceRefresh: true);

        $this->assertTrue($snapshot['live']);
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
            ->assertSeeText('Publish Official Barangay Advisory');

        // Staff publishes Walang Pasok advisory with email blast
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
