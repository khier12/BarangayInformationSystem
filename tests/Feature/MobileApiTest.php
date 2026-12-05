<?php

namespace Tests\Feature;

use App\Models\Household;
use App\Models\IncidentReport;
use App\Models\MobileApiToken;
use App\Models\Payment;
use App\Models\Resident;
use App\Models\ServiceRequest;
use App\Models\User;
use Illuminate\Auth\Notifications\ResetPassword;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class MobileApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_health_and_services_endpoints_are_publicly_accessible(): void
    {
        $this->getJson('/api/v1/health')
            ->assertOk()
            ->assertJsonPath('status', 'ok')
            ->assertJsonPath('app', 'Kay-Anlog Connect API');

        $this->getJson('/api/v1/services')
            ->assertOk()
            ->assertJsonCount(4, 'services')
            ->assertJsonPath('services.0.type', 'Barangay Clearance')
            ->assertJsonPath('services.0.fee_amount', 50);
    }

    public function test_verified_resident_can_login_view_dashboard_and_logout(): void
    {
        $household = Household::factory()->create([
            'household_number' => 'HH-0104',
            'household_head' => 'Juan Santos Dela Cruz',
        ]);
        $resident = Resident::factory()->create([
            'household_id' => $household->id,
            'first_name' => 'Juan',
            'last_name' => 'Dela Cruz',
            'address' => 'Purok 4, Ilang-Ilang St., Kay-Anlog',
            'is_voter' => true,
        ]);
        $user = User::factory()->create([
            'name' => $resident->full_name,
            'email' => 'juan@example.com',
            'password' => Hash::make('SecretPass123'),
            'role' => 'resident',
            'resident_id' => $resident->id,
        ]);

        $loginResponse = $this->postJson('/api/v1/auth/login', [
            'email' => 'juan@example.com',
            'password' => 'SecretPass123',
            'device_name' => 'flutter-test',
        ]);

        $loginResponse->assertOk()
            ->assertJsonPath('user.email', 'juan@example.com')
            ->assertJsonPath('user.is_verified_resident', true)
            ->assertJsonPath('user.resident.household.household_number', 'HH-0104');

        $token = $loginResponse->json('token');
        $this->assertIsString($token);

        $this->withToken($token)
            ->getJson('/api/v1/dashboard')
            ->assertOk()
            ->assertJsonPath('user.id', $user->id)
            ->assertJsonPath('request_counts.total', 0)
            ->assertJsonPath('incident_counts.total', 0)
            ->assertJsonCount(4, 'services');

        $this->withToken($token)
            ->postJson('/api/v1/auth/logout')
            ->assertOk();

        $this->withToken($token)
            ->getJson('/api/v1/auth/me')
            ->assertUnauthorized();
    }

    public function test_staff_account_cannot_login_to_resident_mobile_api(): void
    {
        User::factory()->create([
            'email' => 'staff@example.com',
            'password' => Hash::make('StaffPass123'),
            'role' => 'staff',
            'resident_id' => null,
        ]);

        $this->postJson('/api/v1/auth/login', [
            'email' => 'staff@example.com',
            'password' => 'StaffPass123',
        ])->assertForbidden();
    }

    public function test_resident_can_register_with_16_char_registration_code(): void
    {
        $plainCode = 'A1B2C3D4E5F60718';
        $resident = Resident::factory()->create([
            'first_name' => 'Maria',
            'last_name' => 'Santos',
        ]);
        $resident->forceFill([
            'registration_code_hash' => hash('sha256', $plainCode),
            'registration_code_expires_at' => now()->addDays(2),
            'registration_code_issued_at' => now(),
        ])->save();

        $response = $this->postJson('/api/v1/auth/register', [
            'registration_code' => 'A1B2-C3D4-E5F6-0718',
            'email' => 'maria@example.com',
            'password' => 'Password123',
            'password_confirmation' => 'Password123',
        ]);

        $response->assertCreated()
            ->assertJsonPath('user.resident_id', $resident->id)
            ->assertJsonPath('user.is_verified_resident', true);

        $this->assertDatabaseHas('users', [
            'email' => 'maria@example.com',
            'resident_id' => $resident->id,
            'role' => 'resident',
        ]);
        $this->assertNull($resident->fresh()->registration_code_hash);
    }

    public function test_verified_resident_can_submit_certificate_blotter_and_select_cash_payment(): void
    {
        $resident = Resident::factory()->create();
        $user = User::factory()->create([
            'role' => 'resident',
            'resident_id' => $resident->id,
        ]);
        $issued = MobileApiToken::issueFor($user);
        $token = $issued['plainTextToken'];

        $certResponse = $this->withToken($token)
            ->postJson('/api/v1/requests/certificate', [
                'certificate_type' => 'Barangay Clearance',
                'purpose' => 'Local Employment Requirement',
            ]);

        $certResponse->assertCreated()
            ->assertJsonPath('request.certificate_type', 'Barangay Clearance')
            ->assertJsonPath('request.fee_amount', 50)
            ->assertJsonPath('request.status', ServiceRequest::STATUS_PENDING);

        $requestId = $certResponse->json('request.id');

        $this->assertDatabaseHas('service_requests', [
            'id' => $requestId,
            'resident_id' => $resident->id,
            'certificate_type' => 'Barangay Clearance',
            'status' => ServiceRequest::STATUS_PENDING,
        ]);

        // Simulate staff approving the request to Awaiting Payment on the web dashboard
        ServiceRequest::query()->whereKey($requestId)->update([
            'status' => ServiceRequest::STATUS_AWAITING_PAYMENT,
            'reviewed_at' => now(),
            'response_note' => 'Approved. Please settle ₱50.00 fee.',
        ]);

        $this->withToken($token)
            ->postJson("/api/v1/requests/{$requestId}/cash-payment")
            ->assertOk()
            ->assertJsonPath('request.latest_payment.provider', Payment::PROVIDER_CASH)
            ->assertJsonPath('request.latest_payment.status', Payment::STATUS_PENDING);

        // Also test switching to PayPal online payment checkout and verifying status via mobile API
        config([
            'payments.public_url' => 'http://127.0.0.1:8000',
            'payments.paypal.mode' => 'sandbox',
            'payments.paypal.client_id' => 'paypal_client_fixture',
            'payments.paypal.client_secret' => 'paypal_secret_fixture',
        ]);
        Http::fake([
            'https://api-m.sandbox.paypal.com/v1/oauth2/token' => Http::response(['access_token' => 'test_token']),
            'https://api-m.sandbox.paypal.com/v2/checkout/orders' => Http::response([
                'id' => '5MOB190127TN36471',
                'status' => 'PAYER_ACTION_REQUIRED',
                'links' => [
                    ['rel' => 'payer-action', 'href' => 'https://www.sandbox.paypal.com/checkoutnow?token=5MOB190127TN36471'],
                ],
            ], 201),
        ]);

        $onlineResponse = $this->withToken($token)
            ->postJson("/api/v1/requests/{$requestId}/online-payment")
            ->assertOk()
            ->assertJsonPath('checkout_url', 'https://www.sandbox.paypal.com/checkoutnow?token=5MOB190127TN36471')
            ->assertJsonPath('request.latest_payment.provider', Payment::PROVIDER_PAYPAL)
            ->assertJsonPath('request.latest_payment.status', Payment::STATUS_PENDING);

        $paymentPublicId = $onlineResponse->json('payment_public_id');
        Http::fake([
            'https://api-m.sandbox.paypal.com/v1/oauth2/token' => Http::response(['access_token' => 'test_token']),
            'https://api-m.sandbox.paypal.com/v2/checkout/orders/5MOB190127TN36471' => Http::response([
                'id' => '5MOB190127TN36471',
                'status' => 'APPROVED',
                'purchase_units' => [[
                    'reference_id' => $paymentPublicId,
                    'amount' => ['currency_code' => 'PHP', 'value' => '50.00'],
                ]],
            ]),
            'https://api-m.sandbox.paypal.com/v2/checkout/orders/5MOB190127TN36471/capture' => Http::response([
                'id' => '5MOB190127TN36471',
                'status' => 'COMPLETED',
                'purchase_units' => [[
                    'reference_id' => $paymentPublicId,
                    'payments' => [
                        'captures' => [[
                            'id' => 'CAPMOB001',
                            'status' => 'COMPLETED',
                            'amount' => ['currency_code' => 'PHP', 'value' => '50.00'],
                        ]],
                    ],
                ]],
            ]),
        ]);

        $this->withToken($token)
            ->getJson("/api/v1/payments/{$paymentPublicId}/status")
            ->assertOk()
            ->assertJsonPath('status', Payment::STATUS_PAID)
            ->assertJsonPath('request.status', ServiceRequest::STATUS_COMPLETED)
            ->assertJsonPath('request.latest_payment.receipt_number', 'CAPMOB001');

        // Also test blotter request filing
        $this->withToken($token)
            ->postJson('/api/v1/requests/blotter', [
                'respondent' => 'Neighbor A',
                'incident' => 'Repeated late-night noise disturbance near Block 4.',
            ])
            ->assertCreated()
            ->assertJsonPath('request.type', ServiceRequest::TYPE_BLOTTER);

        $this->withToken($token)
            ->getJson('/api/v1/requests')
            ->assertOk()
            ->assertJsonCount(2, 'requests');
    }

    public function test_verified_resident_can_file_incident_report_with_photo_and_update_password(): void
    {
        Storage::fake('local');

        $resident = Resident::factory()->create();
        $user = User::factory()->create([
            'password' => Hash::make('OldPassword123'),
            'role' => 'resident',
            'resident_id' => $resident->id,
        ]);
        $issued = MobileApiToken::issueFor($user);
        $token = $issued['plainTextToken'];

        $file = UploadedFile::fake()->image('evidence.jpg', 640, 480);

        $incidentResponse = $this->withToken($token)
            ->post('/api/v1/incidents', [
                'category' => 'noise_complaint',
                'location' => 'Purok 4, Ilang-Ilang St.',
                'description' => 'Loud karaoke past 10:00 PM near Block 4 corner store.',
                'keep_identity_confidential' => true,
                'evidence' => $file,
            ], ['Accept' => 'application/json']);

        $incidentResponse->assertCreated()
            ->assertJsonPath('incident.category', 'noise_complaint')
            ->assertJsonPath('incident.status', IncidentReport::STATUS_SUBMITTED)
            ->assertJsonPath('incident.has_evidence', true)
            ->assertJsonPath('incident.keep_identity_confidential', true);

        $this->withToken($token)
            ->getJson('/api/v1/incidents')
            ->assertOk()
            ->assertJsonCount(1, 'incidents');

        $this->withToken($token)
            ->patchJson('/api/v1/profile/password', [
                'current_password' => 'OldPassword123',
                'password' => 'NewPassword456',
                'password_confirmation' => 'NewPassword456',
            ])
            ->assertOk();

        $this->assertTrue(Hash::check('NewPassword456', $user->fresh()->password));
    }

    public function test_resident_can_request_and_complete_password_reset_via_mobile_api(): void
    {
        Notification::fake();

        $resident = Resident::factory()->create();
        $user = User::factory()->create([
            'email' => 'reset-me@example.com',
            'password' => Hash::make('OldSecret123'),
            'role' => 'resident',
            'resident_id' => $resident->id,
        ]);
        $existingToken = MobileApiToken::issueFor($user)['plainTextToken'];

        $this->postJson('/api/v1/auth/forgot-password', [
            'email' => 'reset-me@example.com',
        ])->assertOk()
            ->assertJsonPath('message', 'A password reset link has been sent to your email address.');

        $resetToken = null;
        Notification::assertSentTo(
            $user,
            ResetPassword::class,
            function (ResetPassword $notification) use (&$resetToken): bool {
                $resetToken = $notification->token;

                return true;
            },
        );

        $this->assertIsString($resetToken);

        $this->postJson('/api/v1/auth/reset-password', [
            'token' => $resetToken,
            'email' => 'reset-me@example.com',
            'password' => 'FreshPassword789',
            'password_confirmation' => 'FreshPassword789',
        ])->assertOk();

        $this->assertTrue(Hash::check('FreshPassword789', $user->fresh()->password));
        $this->withToken($existingToken)->getJson('/api/v1/auth/me')->assertUnauthorized();
    }

    public function test_app_version_endpoint_is_public_and_returns_configured_release_metadata(): void
    {
        config()->set('mobile_app.latest_version', '1.2.0');
        config()->set('mobile_app.latest_build', 4);
        config()->set('mobile_app.min_supported_version', '1.1.0');
        config()->set('mobile_app.download_url', '');
        config()->set('mobile_app.release_notes', 'Faster blotter updates and bug fixes.');

        $this->getJson('/api/v1/app-version')
            ->assertOk()
            ->assertExactJson([
                'app' => 'Kay-Anlog Connect',
                'latest_version' => '1.2.0',
                'latest_build' => 4,
                'min_supported_version' => '1.1.0',
                'download_url' => route('download.android'),
                'release_notes' => 'Faster blotter updates and bug fixes.',
            ]);
    }

    public function test_throttled_endpoints_use_isolated_rate_limit_buckets_and_auth_runs_before_throttle(): void
    {
        for ($i = 0; $i < 6; $i++) {
            $this->getJson('/chatbot/history')->assertOk();
        }

        $this->postJson('/api/v1/auth/forgot-password', [
            'email' => 'missing-user@example.test',
        ])->assertUnprocessable();

        $this->postJson('/api/v1/auth/reset-password', [
            'token' => 'invalid-token',
            'email' => 'missing-user@example.test',
            'password' => 'Password123!',
            'password_confirmation' => 'Password123!',
        ])->assertUnprocessable();

        $this->patchJson('/api/v1/profile/password', [
            'current_password' => 'OldPassword123',
            'password' => 'NewPassword456',
            'password_confirmation' => 'NewPassword456',
        ])->assertUnauthorized();
    }
}
