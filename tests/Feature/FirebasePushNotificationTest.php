<?php

namespace Tests\Feature;

use App\Jobs\SendCivicAdvisoryPushBlast;
use App\Jobs\SendResidentPushNotification;
use App\Models\IncidentReport;
use App\Models\MobileApiToken;
use App\Models\MobileDeviceToken;
use App\Models\Payment;
use App\Models\Resident;
use App\Models\ServiceRequest;
use App\Models\User;
use App\Support\CertificateIssuance;
use App\Support\CivicAdvisoryAutoPublisher;
use App\Support\FirebaseCloudMessaging;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Facades\Queue;
use Tests\TestCase;

class FirebasePushNotificationTest extends TestCase
{
    use RefreshDatabase;

    public function test_mobile_resident_can_register_and_remove_fcm_push_token(): void
    {
        $residentUser = User::factory()->create(['role' => 'resident']);
        $apiToken = MobileApiToken::issueFor($residentUser, 'Android Phone')['plainTextToken'];
        $fcmToken = 'fcm-device-token-'.str_repeat('a1b2', 12);

        $this->withToken($apiToken)
            ->postJson('/api/v1/devices/push-token', [
                'token' => $fcmToken,
                'platform' => 'android',
                'device_name' => 'Samsung Galaxy A54',
            ])
            ->assertOk()
            ->assertJson(['registered' => true]);

        $this->assertDatabaseHas('mobile_device_tokens', [
            'user_id' => $residentUser->id,
            'token' => $fcmToken,
            'platform' => 'android',
            'device_name' => 'Samsung Galaxy A54',
        ]);

        // Unregistering on logout removes only that token
        $this->withToken($apiToken)
            ->deleteJson('/api/v1/devices/push-token', [
                'token' => $fcmToken,
            ])
            ->assertOk()
            ->assertJson(['removed' => true]);

        $this->assertDatabaseMissing('mobile_device_tokens', [
            'token' => $fcmToken,
        ]);
    }

    public function test_fcm_v1_signs_service_account_jwt_sends_push_and_prunes_unregistered_tokens(): void
    {
        $keyConfig = [
            'private_key_bits' => 2048,
            'private_key_type' => OPENSSL_KEYTYPE_RSA,
        ];
        $keyResource = @openssl_pkey_new($keyConfig);
        if ($keyResource === false) {
            $caFile = (string) ini_get('openssl.cafile');
            $candidates = array_filter([
                $caFile !== '' ? dirname($caFile).DIRECTORY_SEPARATOR.'openssl.cnf' : null,
                dirname(PHP_BINARY).DIRECTORY_SEPARATOR.'extras'.DIRECTORY_SEPARATOR.'ssl'.DIRECTORY_SEPARATOR.'openssl.cnf',
            ]);
            foreach ($candidates as $cnfPath) {
                if (is_file($cnfPath)) {
                    $keyConfig['config'] = $cnfPath;
                    $keyResource = @openssl_pkey_new($keyConfig);
                    if ($keyResource !== false) {
                        break;
                    }
                }
            }
        }
        $this->assertNotFalse($keyResource);
        openssl_pkey_export($keyResource, $privateKeyPem, null, $keyConfig);

        $credentialsJson = json_encode([
            'project_id' => 'kaconnect-test-proj',
            'client_email' => 'firebase-adminsdk@kaconnect-test-proj.iam.gserviceaccount.com',
            'private_key' => $privateKeyPem,
        ], JSON_THROW_ON_ERROR);

        config([
            'firebase.project_id' => 'kaconnect-test-proj',
            'firebase.credentials_json' => base64_encode($credentialsJson),
        ]);
        Cache::flush();

        $residentUser = User::factory()->create(['role' => 'resident']);
        $validToken = 'valid-token-'.str_repeat('x9', 20);
        $staleToken = 'stale-token-'.str_repeat('z0', 20);

        MobileDeviceToken::query()->create(['user_id' => $residentUser->id, 'token' => $validToken, 'platform' => 'android']);
        MobileDeviceToken::query()->create(['user_id' => $residentUser->id, 'token' => $staleToken, 'platform' => 'android']);

        Http::fake([
            'https://oauth2.googleapis.com/token' => Http::response([
                'access_token' => 'ya29.fake-google-access-token',
                'expires_in' => 3600,
                'token_type' => 'Bearer',
            ], 200),
            'https://fcm.googleapis.com/v1/projects/kaconnect-test-proj/messages:send' => function ($request) use ($validToken) {
                $token = $request->data()['message']['token'] ?? '';
                if ($token === $validToken) {
                    return Http::response(['name' => 'projects/kaconnect-test-proj/messages/12345'], 200);
                }

                return Http::response([
                    'error' => [
                        'code' => 404,
                        'status' => 'NOT_FOUND',
                        'details' => [['errorCode' => 'UNREGISTERED']],
                    ],
                ], 404);
            },
        ]);

        $fcm = new FirebaseCloudMessaging;
        $this->assertTrue($fcm->isConfigured());

        $result = $fcm->sendToTokens(
            tokens: [$validToken, $staleToken],
            title: 'URGENT: WALANG PASOK',
            body: 'Classes suspended across Calamba City.',
            data: ['type' => 'civic_advisory', 'advisory_id' => 9],
            urgent: true,
        );

        $this->assertSame(1, $result['sent']);
        $this->assertSame(1, $result['failed']);
        $this->assertSame(1, $result['pruned']);

        // Valid token kept; UNREGISTERED token automatically pruned
        $this->assertDatabaseHas('mobile_device_tokens', ['token' => $validToken]);
        $this->assertDatabaseMissing('mobile_device_tokens', ['token' => $staleToken]);

        Http::assertSent(function ($request): bool {
            return str_contains($request->url(), 'fcm.googleapis.com/v1/projects/kaconnect-test-proj/messages:send')
                && $request->hasHeader('Authorization', 'Bearer ya29.fake-google-access-token')
                && ($request->data()['message']['android']['notification']['channel_id'] ?? '') === 'kaconnect_urgent_alerts';
        });
    }

    public function test_auto_advisory_request_review_certificate_issuance_and_incident_update_dispatch_push_jobs(): void
    {
        Queue::fake([
            SendCivicAdvisoryPushBlast::class,
            SendResidentPushNotification::class,
        ]);
        Mail::fake();

        $staff = User::factory()->create(['role' => 'staff']);
        $resident = Resident::factory()->create();
        $residentUser = User::factory()->create([
            'role' => 'resident',
            'resident_id' => $resident->id,
        ]);

        // 1. Auto-detected #WalangPasok alert dispatches push blast
        app(CivicAdvisoryAutoPublisher::class)->simulateScenario('social_suspension', sendEmailBlast: false);
        Queue::assertPushed(SendCivicAdvisoryPushBlast::class);

        // 2. Staff reviewing a certificate request dispatches push notification to resident
        $serviceRequest = ServiceRequest::factory()->create([
            'resident_id' => $resident->id,
            'type' => ServiceRequest::TYPE_CERTIFICATE,
            'certificate_type' => 'Barangay Clearance',
            'status' => ServiceRequest::STATUS_PENDING,
        ]);

        $this->actingAs($staff)
            ->post(route('service-requests.review', $serviceRequest), [
                'decision' => 'complete',
                'response_note' => 'Approved. Ready for fee payment.',
            ])
            ->assertRedirect(route('service-requests.show', $serviceRequest));

        Queue::assertPushed(SendResidentPushNotification::class, fn (SendResidentPushNotification $job): bool => $job->userId === $residentUser->id
            && str_contains($job->title, 'Approved'));

        // 3. Certificate issuance after payment dispatches pickup push notification
        $serviceRequest->refresh();
        $payment = $serviceRequest->payments()->create([
            'provider' => Payment::PROVIDER_MAYA,
            'amount' => $serviceRequest->fee_amount,
            'status' => Payment::STATUS_PAID,
            'paid_at' => now(),
        ]);
        app(CertificateIssuance::class)->issue($serviceRequest, $payment);

        Queue::assertPushed(SendResidentPushNotification::class, fn (SendResidentPushNotification $job): bool => $job->userId === $residentUser->id
            && str_contains($job->title, 'Payment Confirmed'));

        // 4. Staff updating an Online Sumbong incident report dispatches push notification
        $incident = IncidentReport::factory()->create([
            'resident_id' => $resident->id,
            'status' => IncidentReport::STATUS_SUBMITTED,
        ]);

        $this->actingAs($staff)
            ->post(route('incident-reports.update', $incident), [
                'action' => 'accept',
                'team' => 'tanod',
                'message' => 'Barangay Tanod team dispatched.',
            ])
            ->assertRedirect(route('incident-reports.show', $incident));

        Queue::assertPushed(SendResidentPushNotification::class, fn (SendResidentPushNotification $job): bool => $job->userId === $residentUser->id
            && str_contains($job->title, 'Online Sumbong'));
    }
}
