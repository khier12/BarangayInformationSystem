<?php

namespace Tests\Feature;

use App\Models\Certificate;
use App\Models\Payment;
use App\Models\Resident;
use App\Models\ServiceRequest;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\Http;
use PHPUnit\Framework\Attributes\TestWith;
use Tests\TestCase;

class PaymentControllerTest extends TestCase
{
    use RefreshDatabase;

    private const SANDBOX_API = 'https://api-m.sandbox.paypal.com';

    protected function setUp(): void
    {
        parent::setUp();
        config([
            'payments.public_url' => 'https://bis.example.test',
            'payments.paypal.mode' => 'sandbox',
            'payments.paypal.client_id' => 'paypal_client_fixture',
            'payments.paypal.client_secret' => 'paypal_secret_fixture',
            'payments.paypal.webhook_id' => 'WH-FIXTURE-12345',
        ]);
        Http::preventStrayRequests();
    }

    public function test_staff_approval_with_a_fee_waits_for_payment(): void
    {
        $serviceRequest = ServiceRequest::factory()->create();

        $this->actingAs(User::factory()->create())->post(route('service-requests.review', $serviceRequest), [
            'decision' => 'complete',
            'response_note' => 'Please settle fee via PayPal or cash.',
        ])->assertRedirect(route('service-requests.show', $serviceRequest));

        $this->assertSame(ServiceRequest::STATUS_AWAITING_PAYMENT, $serviceRequest->fresh()->status);
        $this->assertSame('50.00', $serviceRequest->fresh()->fee_amount);
        $this->assertDatabaseCount('certificates', 0);
        $this->assertDatabaseCount('payments', 0);
    }

    public function test_resident_starts_one_paypal_checkout_using_server_fee_and_reuses_it(): void
    {
        [$user, $serviceRequest] = $this->awaitingPaymentRequest();
        $this->fakeCreateOrder('5O190127TN364715T');

        $this->actingAs($user)->post(route('account.requests.payment.store', $serviceRequest), [
            'amount' => 1, 'fee_amount' => 1, 'status' => 'paid',
        ])->assertRedirect('https://www.sandbox.paypal.com/checkoutnow?token=5O190127TN364715T');

        $this->post(route('account.requests.payment.store', $serviceRequest))
            ->assertRedirect('https://www.sandbox.paypal.com/checkoutnow?token=5O190127TN364715T');

        $payment = Payment::query()->sole();
        $this->assertSame(Payment::PROVIDER_PAYPAL, $payment->provider);
        $this->assertSame(Payment::STATUS_PENDING, $payment->status);
        $this->assertSame('50.00', $payment->amount);
        $this->assertFalse($payment->provider_livemode);
        $this->assertSame('5O190127TN364715T', $payment->provider_reference);

        // 1 OAuth token request + 1 Create Order request (second store reuses pending payment)
        Http::assertSentCount(2);
        Http::assertSent(fn (Request $request): bool => $request->method() === 'POST'
            && $request->url() === self::SANDBOX_API.'/v2/checkout/orders'
            && $request['intent'] === 'CAPTURE'
            && data_get($request->data(), 'purchase_units.0.amount.currency_code') === 'PHP'
            && data_get($request->data(), 'purchase_units.0.amount.value') === '50.00'
            && data_get($request->data(), 'purchase_units.0.reference_id') === $payment->public_id);

        $this->get(route('account.requests.show', $serviceRequest))
            ->assertSeeText('Continue to PayPal')
            ->assertSeeText('Confirmation is automatic.')
            ->assertDontSee('paypal_secret_fixture');
        $this->assertDatabaseCount('certificates', 0);
    }

    #[TestWith(['payments.paypal.client_id', ''])]
    #[TestWith(['payments.paypal.client_secret', ''])]
    #[TestWith(['payments.paypal.mode', 'invalid'])]
    public function test_unconfigured_paypal_shows_feedback_without_creating_a_payment(string $setting, string $value): void
    {
        [$user, $serviceRequest] = $this->awaitingPaymentRequest();
        config([$setting => $value]);

        $this->actingAs($user)->from(route('account.requests.show', $serviceRequest))
            ->post(route('account.requests.payment.store', $serviceRequest))
            ->assertRedirect(route('account.requests.show', $serviceRequest))
            ->assertSessionHasErrors('payment');

        $this->get(route('account.requests.show', $serviceRequest))
            ->assertSeeText('Online payment is not available yet.');
        $this->assertDatabaseCount('payments', 0);
        Http::assertNothingSent();
    }

    #[TestWith(['http://127.0.0.1:8000'])]
    #[TestWith(['https://192.168.68.108'])]
    public function test_live_mode_requires_public_https_url(string $publicUrl): void
    {
        [$user, $serviceRequest] = $this->awaitingPaymentRequest();
        config([
            'payments.paypal.mode' => 'live',
            'payments.public_url' => $publicUrl,
        ]);

        $this->actingAs($user)->from(route('account.requests.show', $serviceRequest))
            ->post(route('account.requests.payment.store', $serviceRequest))
            ->assertRedirect(route('account.requests.show', $serviceRequest))
            ->assertSessionHasErrors('payment');

        $this->assertDatabaseCount('payments', 0);
        Http::assertNothingSent();
    }

    public function test_checkout_failure_preserves_existing_cash_selection(): void
    {
        [$user, $serviceRequest] = $this->awaitingPaymentRequest();
        $cashPayment = Payment::factory()->cash()->for($serviceRequest)->create();
        Http::fake([
            self::SANDBOX_API.'/v1/oauth2/token' => Http::response(['access_token' => 'test_token']),
            self::SANDBOX_API.'/v2/checkout/orders' => Http::response(['name' => 'INTERNAL_SERVER_ERROR'], 503),
        ]);

        $this->actingAs($user)->from(route('account.requests.show', $serviceRequest))
            ->post(route('account.requests.payment.store', $serviceRequest))
            ->assertSessionHasErrors('payment');

        $this->assertDatabaseCount('payments', 1);
        $this->assertSame(Payment::STATUS_PENDING, $cashPayment->fresh()->status);
        $this->assertDatabaseCount('certificates', 0);
    }

    public function test_checkout_connection_failure_does_not_create_an_unusable_payment(): void
    {
        [$user, $serviceRequest] = $this->awaitingPaymentRequest();
        Http::fake([self::SANDBOX_API.'/*' => Http::failedConnection()]);

        $this->actingAs($user)->post(route('account.requests.payment.store', $serviceRequest))
            ->assertSessionHasErrors('payment');

        $this->assertDatabaseCount('payments', 0);
        $this->assertDatabaseCount('certificates', 0);
    }

    #[TestWith(['https://untrusted.example/checkoutnow?token=5O190127TN364715T'])]
    #[TestWith(['https://www.paypal.com/checkoutnow?token=5O190127TN364715T'])]
    public function test_unexpected_checkout_host_does_not_create_a_payment(string $checkoutUrl): void
    {
        [$user, $serviceRequest] = $this->awaitingPaymentRequest();
        Http::fake([
            self::SANDBOX_API.'/v1/oauth2/token' => Http::response(['access_token' => 'test_token']),
            self::SANDBOX_API.'/v2/checkout/orders' => Http::response([
                'id' => '5O190127TN364715T',
                'status' => 'PAYER_ACTION_REQUIRED',
                'links' => [
                    ['rel' => 'payer-action', 'href' => $checkoutUrl],
                ],
            ], 201),
        ]);

        $this->actingAs($user)->post(route('account.requests.payment.store', $serviceRequest))
            ->assertSessionHasErrors('payment');

        $this->assertDatabaseCount('payments', 0);
        $this->assertDatabaseCount('certificates', 0);
    }

    public function test_paypal_return_captures_approved_order_and_redirects_authenticated_resident_idempotently(): void
    {
        [$user, $serviceRequest] = $this->awaitingPaymentRequest();
        $payment = Payment::factory()->paypal(liveMode: false)->for($serviceRequest)->create([
            'provider_reference' => '5O190127TN364715T',
        ]);

        Http::fake([
            self::SANDBOX_API.'/v1/oauth2/token' => Http::response(['access_token' => 'test_token']),
            self::SANDBOX_API.'/v2/checkout/orders/5O190127TN364715T' => Http::response($this->orderPayload($payment, 'APPROVED')),
            self::SANDBOX_API.'/v2/checkout/orders/5O190127TN364715T/capture' => Http::response($this->orderPayload($payment, 'COMPLETED', 'CAP123456789')),
        ]);

        $this->actingAs($user)
            ->get(route('payments.paypal.return', ['payment' => $payment, 'token' => '5O190127TN364715T']))
            ->assertRedirect(route('account.requests.show', $serviceRequest))
            ->assertSessionHas('success');

        $payment->refresh();
        $this->assertSame(Payment::STATUS_PAID, $payment->status);
        $this->assertSame('CAP123456789', $payment->provider_payment_id);
        $this->assertSame('CAP123456789', $payment->receipt_number);
        $this->assertSame(ServiceRequest::STATUS_COMPLETED, $serviceRequest->fresh()->status);
        $this->assertDatabaseCount('certificates', 1);

        // Duplicate return is idempotent and does not issue a second certificate
        $this->actingAs($user)
            ->get(route('payments.paypal.return', ['payment' => $payment, 'token' => '5O190127TN364715T']))
            ->assertRedirect(route('account.requests.show', $serviceRequest))
            ->assertSessionHas('success');

        $this->assertDatabaseCount('certificates', 1);
    }

    public function test_paypal_return_renders_standalone_result_for_mobile_browser_and_rejects_wrong_token(): void
    {
        [, $serviceRequest] = $this->awaitingPaymentRequest();
        $payment = Payment::factory()->paypal(liveMode: false)->for($serviceRequest)->create([
            'provider_reference' => '7M190127TN364715X',
        ]);

        $this->get(route('payments.paypal.return', ['payment' => $payment, 'token' => 'WRONGTOKEN']))
            ->assertNotFound();

        Http::fake([
            self::SANDBOX_API.'/v1/oauth2/token' => Http::response(['access_token' => 'test_token']),
            self::SANDBOX_API.'/v2/checkout/orders/7M190127TN364715X' => Http::response($this->orderPayload($payment, 'APPROVED')),
            self::SANDBOX_API.'/v2/checkout/orders/7M190127TN364715X/capture' => Http::response($this->orderPayload($payment, 'COMPLETED', 'CAP987654321')),
        ]);

        $this->get(route('payments.paypal.return', ['payment' => $payment, 'token' => '7M190127TN364715X']))
            ->assertOk()
            ->assertSeeText('Payment Confirmed!')
            ->assertSeeText('CAP987654321');

        $this->assertSame(Payment::STATUS_PAID, $payment->fresh()->status);
        $this->assertDatabaseCount('certificates', 1);
    }

    public function test_paypal_cancel_handles_mobile_page_and_web_redirect(): void
    {
        [$user, $serviceRequest] = $this->awaitingPaymentRequest();
        $payment = Payment::factory()->paypal(liveMode: false)->for($serviceRequest)->create([
            'provider_reference' => '8C190127TN364715Z',
        ]);

        $this->get(route('payments.paypal.cancel', ['payment' => $payment, 'token' => 'INVALID']))
            ->assertNotFound();

        $this->get(route('payments.paypal.cancel', ['payment' => $payment, 'token' => '8C190127TN364715Z']))
            ->assertOk()
            ->assertSeeText('Checkout Cancelled');

        $this->actingAs($user)
            ->get(route('payments.paypal.cancel', ['payment' => $payment, 'token' => '8C190127TN364715Z']))
            ->assertRedirect(route('account.requests.show', $serviceRequest))
            ->assertSessionHas('warning');

        $this->assertSame(Payment::STATUS_PENDING, $payment->fresh()->status);
        $this->assertDatabaseCount('certificates', 0);
    }

    public function test_paypal_webhook_verifies_signature_and_captures_approved_order(): void
    {
        [, $serviceRequest] = $this->awaitingPaymentRequest();
        $payment = Payment::factory()->paypal(liveMode: false)->for($serviceRequest)->create([
            'provider_reference' => '4W190127TN364715W',
        ]);

        $webhookHeaders = [
            'PayPal-Transmission-Id' => 'tx-123',
            'PayPal-Transmission-Time' => '2026-12-03T08:00:00Z',
            'PayPal-Cert-Url' => 'https://api.sandbox.paypal.com/v1/notifications/certs/CERT-123',
            'PayPal-Auth-Algo' => 'SHA256withRSA',
            'PayPal-Transmission-Sig' => 'signed-fixture',
        ];
        $eventBody = [
            'id' => 'WH-EVT-1',
            'event_type' => 'CHECKOUT.ORDER.APPROVED',
            'resource' => ['id' => '4W190127TN364715W'],
        ];

        Http::fake([
            self::SANDBOX_API.'/v1/oauth2/token' => Http::response(['access_token' => 'test_token']),
            self::SANDBOX_API.'/v1/notifications/verify-webhook-signature' => Http::sequence()
                ->push(['verification_status' => 'FAILURE'])
                ->push(['verification_status' => 'SUCCESS']),
            self::SANDBOX_API.'/v2/checkout/orders/4W190127TN364715W' => Http::response($this->orderPayload($payment, 'APPROVED')),
            self::SANDBOX_API.'/v2/checkout/orders/4W190127TN364715W/capture' => Http::response($this->orderPayload($payment, 'COMPLETED', 'CAPWEB111')),
        ]);

        // Reject invalid signature
        $this->withHeaders($webhookHeaders)
            ->postJson(route('payments.webhook.paypal'), $eventBody)
            ->assertStatus(401);

        $this->assertSame(Payment::STATUS_PENDING, $payment->fresh()->status);
        $this->assertDatabaseCount('certificates', 0);

        // Accept valid signature and capture order
        $this->withHeaders($webhookHeaders)
            ->postJson(route('payments.webhook.paypal'), $eventBody)
            ->assertOk()
            ->assertJsonPath('received', true);

        $this->assertSame(Payment::STATUS_PAID, $payment->fresh()->status);
        $this->assertSame('CAPWEB111', $payment->fresh()->receipt_number);
        $this->assertSame(ServiceRequest::STATUS_COMPLETED, $serviceRequest->fresh()->status);
        $this->assertDatabaseCount('certificates', 1);
    }

    public function test_return_from_checkout_verifies_order_with_paypal(): void
    {
        [$user, $serviceRequest] = $this->awaitingPaymentRequest();
        $payment = Payment::factory()->paypal(liveMode: false)->for($serviceRequest)->create([
            'provider_reference' => '6R190127TN364715R',
        ]);

        Http::fake([
            self::SANDBOX_API.'/v1/oauth2/token' => Http::response(['access_token' => 'test_token']),
            self::SANDBOX_API.'/v2/checkout/orders/6R190127TN364715R' => Http::response($this->orderPayload($payment, 'COMPLETED', 'CAPRET777')),
        ]);

        $this->actingAs($user)
            ->get(route('account.payments.return', $payment))
            ->assertRedirect(route('account.requests.show', $serviceRequest))
            ->assertSessionHas('success');

        $this->assertSame(Payment::STATUS_PAID, $payment->fresh()->status);
        $this->assertSame(ServiceRequest::STATUS_COMPLETED, $serviceRequest->fresh()->status);
        $this->assertDatabaseCount('certificates', 1);
    }

    public function test_repeated_status_checks_do_not_query_paypal_more_than_once_in_thirty_seconds(): void
    {
        [$user, $serviceRequest] = $this->awaitingPaymentRequest();
        $payment = Payment::factory()->paypal(liveMode: false)->for($serviceRequest)->create([
            'provider_reference' => '3S190127TN364715S',
        ]);

        Http::fake([
            self::SANDBOX_API.'/v1/oauth2/token' => Http::response(['access_token' => 'test_token']),
            self::SANDBOX_API.'/v2/checkout/orders/3S190127TN364715S' => Http::response($this->orderPayload($payment, 'CREATED')),
        ]);

        $this->actingAs($user)
            ->getJson(route('account.payments.status', $payment))
            ->assertOk()
            ->assertJsonPath('status', Payment::STATUS_PENDING);

        $this->getJson(route('account.payments.status', $payment))
            ->assertOk()
            ->assertJsonPath('status', Payment::STATUS_PENDING);

        // 1 OAuth + 1 GET order only
        Http::assertSentCount(2);
    }

    public function test_pending_paypal_checkout_is_checked_and_cancelled_before_switching_to_cash(): void
    {
        [$user, $serviceRequest] = $this->awaitingPaymentRequest();
        $payment = Payment::factory()->paypal(liveMode: false)->for($serviceRequest)->create([
            'provider_reference' => '2C190127TN364715C',
        ]);

        Http::fake([
            self::SANDBOX_API.'/v1/oauth2/token' => Http::response(['access_token' => 'test_token']),
            self::SANDBOX_API.'/v2/checkout/orders/2C190127TN364715C' => Http::response($this->orderPayload($payment, 'CREATED')),
        ]);

        $this->actingAs($user)
            ->post(route('account.requests.cash-payment.store', $serviceRequest))
            ->assertRedirect(route('account.requests.show', $serviceRequest))
            ->assertSessionHas('success');

        $this->assertSame(Payment::STATUS_CANCELLED, $payment->fresh()->status);
        $this->assertSame(Payment::PROVIDER_CASH, $serviceRequest->fresh()->latestPayment->provider);
        $this->get(route('account.requests.show', $serviceRequest))
            ->assertSeeText('CASH PAYMENT')
            ->assertSeeText('Switch to PayPal');
    }

    public function test_switching_to_cash_captures_approved_paypal_order_instead_of_creating_cash(): void
    {
        [$user, $serviceRequest] = $this->awaitingPaymentRequest();
        $payment = Payment::factory()->paypal(liveMode: false)->for($serviceRequest)->create([
            'provider_reference' => '1A190127TN364715A',
        ]);

        Http::fake([
            self::SANDBOX_API.'/v1/oauth2/token' => Http::response(['access_token' => 'test_token']),
            self::SANDBOX_API.'/v2/checkout/orders/1A190127TN364715A' => Http::response($this->orderPayload($payment, 'APPROVED')),
            self::SANDBOX_API.'/v2/checkout/orders/1A190127TN364715A/capture' => Http::response($this->orderPayload($payment, 'COMPLETED', 'CAPSAFE999')),
        ]);

        $this->actingAs($user)
            ->post(route('account.requests.cash-payment.store', $serviceRequest))
            ->assertRedirect(route('account.requests.show', $serviceRequest))
            ->assertSessionHas('success');

        $this->assertSame(Payment::STATUS_PAID, $payment->fresh()->status);
        $this->assertDatabaseCount('payments', 1);
        $this->assertDatabaseCount('certificates', 1);
    }

    public function test_expired_paypal_checkout_closes_and_creates_fresh_checkout(): void
    {
        [$user, $serviceRequest] = $this->awaitingPaymentRequest();
        $oldPayment = Payment::factory()->paypal(liveMode: false)->for($serviceRequest)->create([
            'provider_reference' => '0OLD127TN36471500',
            'expires_at' => now()->subMinute(),
        ]);

        Http::fake([
            self::SANDBOX_API.'/v1/oauth2/token' => Http::response(['access_token' => 'test_token']),
            self::SANDBOX_API.'/v2/checkout/orders/0OLD127TN36471500' => Http::response($this->orderPayload($oldPayment, 'CREATED')),
            self::SANDBOX_API.'/v2/checkout/orders' => Http::response([
                'id' => '9NEW127TN36471599',
                'status' => 'PAYER_ACTION_REQUIRED',
                'links' => [
                    ['rel' => 'payer-action', 'href' => 'https://www.sandbox.paypal.com/checkoutnow?token=9NEW127TN36471599'],
                ],
            ], 201),
        ]);

        $this->actingAs($user)
            ->post(route('account.requests.payment.store', $serviceRequest))
            ->assertRedirect('https://www.sandbox.paypal.com/checkoutnow?token=9NEW127TN36471599');

        $this->assertSame(Payment::STATUS_EXPIRED, $oldPayment->fresh()->status);
        $this->assertSame('9NEW127TN36471599', $serviceRequest->fresh()->latestPayment->provider_reference);
    }

    public function test_staff_can_confirm_cash_payment_and_issue_certificate(): void
    {
        [, $serviceRequest] = $this->awaitingPaymentRequest();
        $cashPayment = Payment::factory()->cash()->for($serviceRequest)->create();
        $staff = User::factory()->create(['role' => 'staff']);

        $this->actingAs($staff)->post(route('payments.cash.confirm', $cashPayment), [
            'receipt_number' => 'OR-2026-0001',
            'payment_note' => 'Paid in cash at Window 2.',
        ])->assertRedirect(route('service-requests.show', $serviceRequest));

        $this->assertSame(Payment::STATUS_PAID, $cashPayment->fresh()->status);
        $this->assertSame('OR-2026-0001', $cashPayment->fresh()->receipt_number);
        $this->assertSame(ServiceRequest::STATUS_COMPLETED, $serviceRequest->fresh()->status);
        $this->assertSame(1, Certificate::query()->count());
    }

    public function test_payments_sync_command_confirms_pending_paypal_payments(): void
    {
        $payment = Payment::factory()->paypal(liveMode: false)->create([
            'provider_reference' => '9SYN127TN364715SY',
        ]);

        Http::fake([
            self::SANDBOX_API.'/v1/oauth2/token' => Http::response(['access_token' => 'test_token']),
            self::SANDBOX_API.'/v2/checkout/orders/9SYN127TN364715SY' => Http::response($this->orderPayload($payment, 'APPROVED')),
            self::SANDBOX_API.'/v2/checkout/orders/9SYN127TN364715SY/capture' => Http::response($this->orderPayload($payment, 'COMPLETED', 'CAPSYNC01')),
        ]);

        $this->artisan('payments:sync')->assertSuccessful();

        $this->assertSame(Payment::STATUS_PAID, $payment->fresh()->status);
        $this->assertDatabaseCount('certificates', 1);
    }

    public function test_resident_cannot_view_or_trigger_another_residents_payment(): void
    {
        [, $serviceRequest] = $this->awaitingPaymentRequest();
        $payment = Payment::factory()->paypal(liveMode: false)->for($serviceRequest)->create();
        $otherResident = Resident::factory()->create();
        $residentTwo = User::factory()->create(['role' => 'resident', 'resident_id' => $otherResident->id]);

        $this->actingAs($residentTwo)
            ->getJson(route('account.payments.status', $payment))
            ->assertNotFound();

        $this->post(route('account.requests.payment.store', $serviceRequest))
            ->assertNotFound();
    }

    public function test_staff_and_resident_live_status_endpoints_reflect_completed_payment_without_reload(): void
    {
        [$residentUser, $serviceRequest] = $this->awaitingPaymentRequest();
        $otherResident = Resident::factory()->create();
        $otherUser = User::factory()->create(['role' => 'resident', 'resident_id' => $otherResident->id]);
        $staff = User::factory()->create(['role' => 'staff']);

        $initialStaff = $this->actingAs($staff)
            ->getJson(route('service-requests.live-status', $serviceRequest))
            ->assertOk()
            ->assertJsonPath('status', ServiceRequest::STATUS_AWAITING_PAYMENT)
            ->assertJsonPath('done', false)
            ->json('signature');

        $this->actingAs($staff)
            ->getJson(route('service-requests.live-status.index'))
            ->assertOk()
            ->assertJsonPath('counts.Awaiting Payment', 1);

        $this->actingAs($otherUser)
            ->getJson(route('account.requests.live-status', $serviceRequest))
            ->assertNotFound();

        $payment = Payment::factory()->paypal(liveMode: false)->for($serviceRequest)->create([
            'provider_reference' => '7LV190127TN364715L',
        ]);
        Http::fake([
            self::SANDBOX_API.'/v1/oauth2/token' => Http::response(['access_token' => 'test_token']),
            self::SANDBOX_API.'/v2/checkout/orders/7LV190127TN364715L' => Http::response($this->orderPayload($payment, 'APPROVED')),
            self::SANDBOX_API.'/v2/checkout/orders/7LV190127TN364715L/capture' => Http::response($this->orderPayload($payment, 'COMPLETED', 'CAPLIVE88')),
        ]);

        $this->get(route('payments.paypal.return', ['payment' => $payment, 'token' => '7LV190127TN364715L']))
            ->assertOk();

        $updatedStaff = $this->actingAs($staff)
            ->getJson(route('service-requests.live-status', $serviceRequest))
            ->assertOk()
            ->assertJsonPath('status', ServiceRequest::STATUS_COMPLETED)
            ->assertJsonPath('payment_provider', Payment::PROVIDER_PAYPAL)
            ->assertJsonPath('payment_status', Payment::STATUS_PAID)
            ->assertJsonPath('receipt_number', 'CAPLIVE88')
            ->assertJsonPath('done', true)
            ->json('signature');

        $this->assertNotSame($initialStaff, $updatedStaff);

        $this->actingAs($residentUser)
            ->getJson(route('account.requests.live-status', $serviceRequest))
            ->assertOk()
            ->assertJsonPath('status', ServiceRequest::STATUS_COMPLETED)
            ->assertJsonPath('done', true);
    }

    public function test_mobile_paypal_return_renders_app_deep_link_even_when_web_session_is_authenticated(): void
    {
        [$user, $serviceRequest] = $this->awaitingPaymentRequest();
        $payment = Payment::factory()->paypal(liveMode: false)->for($serviceRequest)->create([
            'provider_reference' => '9MOB127TN364715M',
        ]);

        Http::fake([
            self::SANDBOX_API.'/v1/oauth2/token' => Http::response(['access_token' => 'test_token']),
            self::SANDBOX_API.'/v2/checkout/orders/9MOB127TN364715M' => Http::response($this->orderPayload($payment, 'APPROVED')),
            self::SANDBOX_API.'/v2/checkout/orders/9MOB127TN364715M/capture' => Http::response($this->orderPayload($payment, 'COMPLETED', 'CAPMOBILE77')),
        ]);

        $expectedDeepLink = 'kaconnect://payment-return?request_id='.$serviceRequest->id.'&status=paid';

        $this->actingAs($user)
            ->get(route('payments.paypal.return', [
                'payment' => $payment,
                'token' => '9MOB127TN364715M',
                'source' => 'mobile',
            ]))
            ->assertOk()
            ->assertSeeText('Payment Confirmed!')
            ->assertSeeText('CAPMOBILE77')
            ->assertSee('href="'.e($expectedDeepLink).'"', false);

        $this->actingAs($user)
            ->get(route('payments.paypal.cancel', [
                'payment' => $payment,
                'token' => '9MOB127TN364715M',
                'source' => 'mobile',
            ]))
            ->assertOk()
            ->assertSeeText('Checkout Cancelled')
            ->assertSee('href="'.e('kaconnect://payment-return?request_id='.$serviceRequest->id.'&status=cancelled').'"', false);
    }

    /** @return array{0: User, 1: ServiceRequest} */
    private function awaitingPaymentRequest(): array
    {
        $resident = Resident::factory()->create();
        $user = User::factory()->create(['role' => 'resident', 'resident_id' => $resident->id]);
        $serviceRequest = ServiceRequest::factory()->create([
            'resident_id' => $resident->id,
            'type' => ServiceRequest::TYPE_CERTIFICATE,
            'certificate_type' => 'Barangay Clearance',
            'fee_amount' => 50,
            'status' => ServiceRequest::STATUS_AWAITING_PAYMENT,
        ]);

        return [$user, $serviceRequest];
    }

    private function fakeCreateOrder(string $orderId): void
    {
        Http::fake([
            self::SANDBOX_API.'/v1/oauth2/token' => Http::response(['access_token' => 'test_token']),
            self::SANDBOX_API.'/v2/checkout/orders' => Http::response([
                'id' => $orderId,
                'status' => 'PAYER_ACTION_REQUIRED',
                'links' => [
                    ['rel' => 'self', 'href' => self::SANDBOX_API.'/v2/checkout/orders/'.$orderId],
                    ['rel' => 'payer-action', 'href' => 'https://www.sandbox.paypal.com/checkoutnow?token='.$orderId],
                ],
            ], 201),
        ]);
    }

    /** @return array<string, mixed> */
    private function orderPayload(Payment $payment, string $status, ?string $captureId = null): array
    {
        $unit = [
            'reference_id' => $payment->public_id,
            'custom_id' => $payment->public_id,
            'amount' => [
                'currency_code' => 'PHP',
                'value' => number_format((float) $payment->amount, 2, '.', ''),
            ],
        ];

        if ($status === 'COMPLETED' && $captureId !== null) {
            $unit['payments'] = [
                'captures' => [[
                    'id' => $captureId,
                    'status' => 'COMPLETED',
                    'amount' => [
                        'currency_code' => 'PHP',
                        'value' => number_format((float) $payment->amount, 2, '.', ''),
                    ],
                ]],
            ];
        }

        return [
            'id' => $payment->provider_reference,
            'status' => $status,
            'purchase_units' => [$unit],
        ];
    }
}
