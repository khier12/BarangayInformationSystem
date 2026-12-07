<?php

namespace App\Http;

use App\Models\Payment;
use App\Models\ServiceRequest;
use Illuminate\Validation\ValidationException;

class OnlinePayments
{
    public function __construct(
        public PayPalPayments $paypal,
        public MayaPayments $maya,
    ) {}

    public function anyConfigured(): bool
    {
        return $this->isConfigured(Payment::PROVIDER_MAYA) || $this->isConfigured(Payment::PROVIDER_PAYPAL);
    }

    public function isConfigured(string $provider): bool
    {
        return match ($provider) {
            Payment::PROVIDER_MAYA => $this->maya->gateway->isConfigured(),
            Payment::PROVIDER_PAYPAL => $this->paypal->gateway->isConfigured(),
            default => false,
        };
    }

    /** @return array{maya: bool, paypal: bool} */
    public function availableProviders(): array
    {
        return [
            Payment::PROVIDER_MAYA => $this->isConfigured(Payment::PROVIDER_MAYA),
            Payment::PROVIDER_PAYPAL => $this->isConfigured(Payment::PROVIDER_PAYPAL),
        ];
    }

    public function start(ServiceRequest $serviceRequest, string $provider = Payment::PROVIDER_PAYPAL, bool $mobile = false): Payment
    {
        if (! in_array($provider, Payment::ONLINE_PROVIDERS, true)) {
            throw ValidationException::withMessages([
                'payment' => 'Unsupported online payment provider.',
            ]);
        }

        $otherPending = $serviceRequest->payments()
            ->whereIn('provider', Payment::ONLINE_PROVIDERS)
            ->where('provider', '!=', $provider)
            ->where('status', Payment::STATUS_PENDING)
            ->latest('id')
            ->first();

        if ($otherPending !== null) {
            $this->close($otherPending);
            if ($otherPending->status === Payment::STATUS_PAID) {
                return $otherPending;
            }
        }

        return match ($provider) {
            Payment::PROVIDER_MAYA => $this->maya->start($serviceRequest, mobile: $mobile),
            Payment::PROVIDER_PAYPAL => $this->paypal->start($serviceRequest, mobile: $mobile),
        };
    }

    public function synchronize(Payment $payment, bool $force = false): void
    {
        match ($payment->provider) {
            Payment::PROVIDER_MAYA => $this->maya->synchronize($payment, force: $force),
            Payment::PROVIDER_PAYPAL => $this->paypal->synchronize($payment, force: $force),
            default => null,
        };
    }

    public function close(Payment $payment): void
    {
        match ($payment->provider) {
            Payment::PROVIDER_MAYA => $this->maya->close($payment),
            Payment::PROVIDER_PAYPAL => $this->paypal->close($payment),
            default => null,
        };
    }
}
