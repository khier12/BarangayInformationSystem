<?php

namespace Tests\Feature;

use App\Http\PhilSms;
use App\Jobs\SendIncidentReportAlert;
use App\Models\IncidentAlertContact;
use App\Models\IncidentReport;
use App\Models\Resident;
use App\Models\User;
use App\Support\IncidentAlertRecipients;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class TextBeeSmsTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();

        config([
            'services.sms.provider' => 'textbee',
            'services.textbee.url' => 'https://api.textbee.dev/api/v1',
            'services.textbee.api_key' => 'txb_test_key',
            'services.textbee.device_id' => 'device-abc-123',
        ]);
        Http::preventStrayRequests();
    }

    public function test_registration_code_is_sent_through_textbee_when_active(): void
    {
        Http::fake([
            'https://api.textbee.dev/api/v1/gateway/devices/device-abc-123/send-sms' => Http::response([
                'data' => [
                    'success' => true,
                    'message' => 'SMS added to queue for processing',
                    'smsBatchId' => 'batch-123',
                    'recipientCount' => 1,
                ],
            ], 201),
        ]);

        $resident = Resident::factory()->create(['contact_number' => '09912197679']);

        $this->actingAs(User::factory()->create())
            ->post(route('residents.registration-code.store', $resident), [
                'identity_confirmed' => '1',
            ])
            ->assertRedirect(route('residents.show', $resident))
            ->assertSessionHasNoErrors();

        $code = session('registration_code');

        Http::assertSentCount(1);
        Http::assertSent(fn (Request $request): bool => $request->url() === 'https://api.textbee.dev/api/v1/gateway/devices/device-abc-123/send-sms'
            && $request->method() === 'POST'
            && $request->hasHeader('x-api-key', 'txb_test_key')
            && $request->hasHeader('Accept', 'application/json')
            && $request['recipients'] === ['+639912197679']
            && str_contains((string) $request['message'], (string) $code));

        $this->assertSame('submitted', $resident->fresh()->registration_code_sms_status);
    }

    public function test_incident_report_alert_dispatches_sms_through_textbee(): void
    {
        Http::fake([
            'https://api.textbee.dev/api/v1/gateway/devices/device-abc-123/send-sms' => Http::response([
                'data' => [
                    'success' => true,
                    'message' => 'SMS added to queue for processing',
                ],
            ], 201),
        ]);

        IncidentAlertContact::query()->create([
            'team' => 'maintenance',
            'contact_name' => 'Maintenance Duty',
            'phone' => '09912197679',
            'email' => null,
            'sms_enabled' => true,
            'email_enabled' => false,
            'is_active' => true,
        ]);

        $report = IncidentReport::factory()->create([
            'category' => 'infrastructure',
            'suggested_team' => 'maintenance',
            'location' => 'Purok 2 Main Road',
            'description' => 'Broken streetlight near the basketball court.',
        ]);

        (new SendIncidentReportAlert($report->id))->handle(
            app(PhilSms::class),
            app(IncidentAlertRecipients::class),
        );

        Http::assertSentCount(1);
        Http::assertSent(fn (Request $request): bool => $request->url() === 'https://api.textbee.dev/api/v1/gateway/devices/device-abc-123/send-sms'
            && $request['recipients'] === ['+639912197679']
            && str_contains((string) $request['message'], $report->reference_number));

        $this->assertSame('submitted', $report->fresh()->alert_sms_status);
    }

    public function test_textbee_handles_client_and_server_errors(): void
    {
        Http::fake([
            'https://api.textbee.dev/api/v1/gateway/devices/device-abc-123/send-sms' => Http::sequence()
                ->push(['message' => 'Invalid API key'], 401)
                ->push(['message' => 'Service unavailable'], 503),
        ]);

        $sms = app(PhilSms::class);

        $this->assertSame('failed', $sms->send('639912197679', 'Test 1'));
        $this->assertSame('unconfirmed', $sms->send('639912197679', 'Test 2'));
    }

    public function test_textbee_returns_unconfirmed_on_connection_failure(): void
    {
        Http::fake([
            'https://api.textbee.dev/api/v1/gateway/devices/device-abc-123/send-sms' => Http::failedConnection(),
        ]);

        $this->assertSame('unconfirmed', app(PhilSms::class)->send('639912197679', 'Test 3'));
    }

    public function test_auto_provider_prefers_textbee_when_configured_and_falls_back_to_philsms(): void
    {
        config([
            'services.sms.provider' => 'auto',
            'services.philsms.url' => 'https://dashboard.philsms.com/api/v3',
            'services.philsms.token' => 'phil-token',
            'services.philsms.sender_id' => 'Barangay',
        ]);

        $sms = app(PhilSms::class);
        $this->assertSame('textbee', $sms->activeProvider());
        $this->assertTrue($sms->isConfigured());

        config(['services.textbee.api_key' => null]);
        $this->assertSame('philsms', $sms->activeProvider());
        $this->assertTrue($sms->isConfigured());
    }
}
