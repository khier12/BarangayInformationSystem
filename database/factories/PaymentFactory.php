<?php

namespace Database\Factories;

use App\Models\Payment;
use App\Models\ServiceRequest;
use Illuminate\Database\Eloquent\Factories\Factory;
use Illuminate\Support\Str;

/**
 * @extends Factory<Payment>
 */
class PaymentFactory extends Factory
{
    /**
     * Define the model's default state.
     *
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'service_request_id' => ServiceRequest::factory()->state([
                'status' => ServiceRequest::STATUS_AWAITING_PAYMENT,
                'fee_amount' => 50,
            ]),
            'provider' => Payment::PROVIDER_PAYPAL,
            'amount' => 50,
            'status' => Payment::STATUS_PENDING,
            'expires_at' => now()->addHour(),
        ];
    }

    public function paid(): static
    {
        return $this->state(fn (): array => [
            'status' => Payment::STATUS_PAID,
            'paid_at' => now(),
        ]);
    }

    public function cash(): static
    {
        return $this->state(fn (): array => [
            'provider' => Payment::PROVIDER_CASH,
            'expires_at' => null,
        ]);
    }

    public function paypal(bool $liveMode = false): static
    {
        $host = $liveMode ? 'www.paypal.com' : 'www.sandbox.paypal.com';

        return $this->state(fn (): array => [
            'provider' => Payment::PROVIDER_PAYPAL,
            'provider_reference' => strtoupper(Str::random(17)),
            'provider_livemode' => $liveMode,
            'checkout_url' => fn (array $attributes): string => "https://{$host}/checkoutnow?token=".$attributes['provider_reference'],
        ]);
    }

    public function maya(bool $liveMode = false): static
    {
        $host = $liveMode ? 'payments.maya.ph' : 'payments-web-sandbox.maya.ph';

        return $this->state(fn (): array => [
            'provider' => Payment::PROVIDER_MAYA,
            'provider_reference' => (string) Str::uuid(),
            'provider_livemode' => $liveMode,
            'checkout_url' => fn (array $attributes): string => "https://{$host}/v2/checkout?id=".$attributes['provider_reference'],
        ]);
    }

    public function expired(): static
    {
        return $this->state(fn (): array => [
            'status' => Payment::STATUS_EXPIRED,
            'expires_at' => now()->subMinute(),
        ]);
    }
}
