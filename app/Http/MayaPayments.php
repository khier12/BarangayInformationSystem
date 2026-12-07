<?php

namespace App\Http;

use App\Models\Payment;
use App\Models\ServiceRequest;
use App\Support\CertificateIssuance;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Validation\ValidationException;

class MayaPayments
{
    public function __construct(public Maya $gateway, public CertificateIssuance $certificates) {}

    public function start(ServiceRequest $serviceRequest, bool $mobile = false): Payment
    {
        if (! $this->gateway->isConfigured()) {
            throw ValidationException::withMessages([
                'payment' => 'Maya / QRPh online payment is not available yet. Please choose another payment method.',
            ]);
        }

        $existing = $serviceRequest->payments()
            ->where('provider', Payment::PROVIDER_MAYA)
            ->where('status', Payment::STATUS_PENDING)
            ->latest('id')
            ->first();

        if ($existing?->expires_at?->isPast()) {
            $this->synchronize($existing, force: true);
        }

        return DB::transaction(function () use ($serviceRequest, $mobile): Payment {
            $lockedRequest = ServiceRequest::query()->lockForUpdate()->findOrFail($serviceRequest->id);
            abort_unless($lockedRequest->type === ServiceRequest::TYPE_CERTIFICATE
                && $lockedRequest->status === ServiceRequest::STATUS_AWAITING_PAYMENT
                && (float) $lockedRequest->fee_amount > 0, 422);

            $pending = $lockedRequest->payments()
                ->where('status', Payment::STATUS_PENDING)
                ->latest('id')
                ->first();

            if ($pending?->provider === Payment::PROVIDER_MAYA) {
                abort_unless($pending->provider_livemode === $this->gateway->isLiveMode(), 422);
                if ($pending->expires_at?->isPast()) {
                    throw ValidationException::withMessages([
                        'payment' => 'We could not close the previous Maya checkout yet. Please try again shortly.',
                    ]);
                }

                return $pending;
            }

            $payment = $lockedRequest->payments()->create([
                'provider' => Payment::PROVIDER_MAYA,
                'provider_livemode' => $this->gateway->isLiveMode(),
                'amount' => $lockedRequest->fee_amount,
                'status' => Payment::STATUS_PENDING,
                'expires_at' => now()->addMinutes(max(1, (int) config('payments.expires_minutes'))),
            ]);

            $checkout = $this->gateway->createCheckout($payment, mobile: $mobile);
            $checkoutId = $checkout['checkoutId'] ?? null;
            $checkoutUrl = $checkout['redirectUrl'] ?? null;

            if (! is_string($checkoutId) || ! preg_match('/\A[0-9a-fA-F-]{20,64}\z/', $checkoutId)
                || ! is_string($checkoutUrl) || ! $this->gateway->isCheckoutUrl($checkoutUrl)) {
                throw ValidationException::withMessages([
                    'payment' => 'Maya returned an unexpected checkout session. Please try again shortly.',
                ]);
            }

            $payment->update([
                'provider_reference' => $checkoutId,
                'checkout_url' => $checkoutUrl,
            ]);
            $pending?->update(['status' => Payment::STATUS_CANCELLED]);

            return $payment;
        });
    }

    /**
     * Apply a verified Maya Checkout response (from GET /checkout/v1/checkouts/{id}).
     *
     * @param  array<string, mixed>  $checkout
     */
    public function applyCheckout(array $checkout): ?Payment
    {
        $checkoutId = $checkout['id'] ?? null;
        if (! is_string($checkoutId) || $checkoutId === '') {
            abort(422);
        }

        $payment = Payment::query()
            ->where('provider', Payment::PROVIDER_MAYA)
            ->where('provider_reference', $checkoutId)
            ->first();

        if ($payment === null) {
            return null;
        }

        $referenceNumber = $checkout['requestReferenceNumber'] ?? null;
        $validIdentity = $payment->provider_livemode === $this->gateway->isLiveMode()
            && is_string($referenceNumber)
            && hash_equals($payment->public_id, $referenceNumber);

        if (! $validIdentity) {
            Log::warning('Maya checkout identity did not match.', ['payment_id' => $payment->public_id]);
            abort(422);
        }

        $paymentStatus = strtoupper((string) ($checkout['paymentStatus'] ?? ''));
        $checkoutStatus = strtoupper((string) ($checkout['status'] ?? ''));

        if ($paymentStatus === 'PAYMENT_SUCCESS') {
            $currency = strtoupper((string) data_get($checkout, 'totalAmount.currency', ''));
            $rawAmount = data_get($checkout, 'totalAmount.amount') ?? data_get($checkout, 'totalAmount.value');
            $amountMatches = is_numeric($rawAmount)
                && (int) round(((float) $rawAmount) * 100) === $payment->amountInCentavos();

            if ($currency !== 'PHP' || ! $amountMatches) {
                Log::warning('Maya checkout amount details did not match.', ['payment_id' => $payment->public_id]);
                abort(422);
            }

            $providerPaymentId = $this->firstNonEmptyString([
                $checkout['transactionReferenceNumber'] ?? null,
                data_get($checkout, 'paymentDetails.responses.efs.paymentTransactionReferenceNo'),
                $checkout['receiptNumber'] ?? null,
                $checkoutId,
            ]);

            $receiptNumber = $this->firstNonEmptyString([
                $checkout['receiptNumber'] ?? null,
                data_get($checkout, 'paymentDetails.responses.efs.receipt.receiptNo'),
                $providerPaymentId,
            ]);

            DB::transaction(function () use ($payment, $providerPaymentId, $receiptNumber): void {
                $serviceRequest = ServiceRequest::query()->lockForUpdate()->findOrFail($payment->service_request_id);
                $lockedPayment = Payment::query()->lockForUpdate()->findOrFail($payment->id);

                if ($lockedPayment->status === Payment::STATUS_PAID) {
                    abort_unless($lockedPayment->provider_payment_id === $providerPaymentId, 409);

                    return;
                }

                $lockedPayment->update([
                    'status' => Payment::STATUS_PAID,
                    'paid_at' => now(),
                    'provider_payment_id' => $providerPaymentId,
                    'receipt_number' => $receiptNumber,
                ]);
                $this->certificates->issue($serviceRequest, $lockedPayment);
            });

            return $payment->refresh();
        }

        if (in_array($paymentStatus, ['PAYMENT_EXPIRED', 'VOIDED'], true) || $checkoutStatus === 'EXPIRED') {
            Payment::query()
                ->whereKey($payment->id)
                ->where('status', Payment::STATUS_PENDING)
                ->update(['status' => Payment::STATUS_EXPIRED]);
        } elseif (in_array($paymentStatus, ['PAYMENT_FAILED', 'PAYMENT_CANCELLED'], true)) {
            Payment::query()
                ->whereKey($payment->id)
                ->where('status', Payment::STATUS_PENDING)
                ->update(['status' => Payment::STATUS_CANCELLED]);
        }

        return $payment->refresh();
    }

    public function synchronize(Payment $payment, bool $force = false): void
    {
        if ($payment->provider !== Payment::PROVIDER_MAYA
            || $payment->status !== Payment::STATUS_PENDING
            || $payment->provider_reference === null
            || ! $this->gateway->isConfigured()) {
            return;
        }

        $query = Payment::query()->whereKey($payment->id)->where('status', Payment::STATUS_PENDING);
        if (! $force) {
            $query->where(function (Builder $query): void {
                $query->whereNull('provider_checked_at')->orWhere('provider_checked_at', '<=', now()->subSeconds(30));
            });
        }
        if ($query->update(['provider_checked_at' => now()]) === 0) {
            return;
        }

        $this->refreshCheckout($payment);
        if ($payment->status === Payment::STATUS_PENDING && $payment->expires_at?->isPast()) {
            $this->close($payment);
        }
    }

    public function close(Payment $payment): void
    {
        if (! $this->gateway->isConfigured()) {
            throw ValidationException::withMessages([
                'payment' => 'We cannot verify the existing Maya checkout right now. Please contact the barangay office before changing payment methods.',
            ]);
        }

        abort_unless($payment->provider_livemode === $this->gateway->isLiveMode(), 422);
        $this->refreshCheckout($payment);
        if ($payment->status !== Payment::STATUS_PENDING) {
            return;
        }

        $nextStatus = $payment->expires_at?->isPast()
            ? Payment::STATUS_EXPIRED
            : Payment::STATUS_CANCELLED;

        Payment::query()
            ->whereKey($payment->id)
            ->where('status', Payment::STATUS_PENDING)
            ->update(['status' => $nextStatus]);

        $payment->refresh();
    }

    private function refreshCheckout(Payment $payment): void
    {
        $checkout = $this->gateway->retrieveCheckout($payment);
        abort_unless(($checkout['id'] ?? null) === $payment->provider_reference, 422);

        $this->applyCheckout($checkout);
        $payment->refresh();
    }

    /** @param  list<mixed>  $candidates */
    private function firstNonEmptyString(array $candidates): string
    {
        foreach ($candidates as $candidate) {
            if (is_string($candidate) && trim($candidate) !== '') {
                return trim($candidate);
            }
        }

        abort(422);
    }
}
