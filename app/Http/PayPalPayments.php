<?php

namespace App\Http;

use App\Models\Payment;
use App\Models\ServiceRequest;
use App\Support\CertificateIssuance;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Validation\ValidationException;

class PayPalPayments
{
    public function __construct(public PayPal $gateway, public CertificateIssuance $certificates) {}

    public function start(ServiceRequest $serviceRequest, bool $mobile = false): Payment
    {
        if (! $this->gateway->isConfigured()) {
            throw ValidationException::withMessages([
                'payment' => 'Online payment is not available yet. Please contact the barangay office or choose cash payment.',
            ]);
        }

        $existing = $serviceRequest->payments()
            ->where('provider', Payment::PROVIDER_PAYPAL)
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

            if ($pending?->provider === Payment::PROVIDER_PAYPAL) {
                abort_unless($pending->provider_livemode === $this->gateway->isLiveMode(), 422);
                if ($pending->expires_at?->isPast()) {
                    throw ValidationException::withMessages([
                        'payment' => 'We could not close the previous PayPal checkout yet. Please try again shortly.',
                    ]);
                }

                return $pending;
            }

            $payment = $lockedRequest->payments()->create([
                'provider' => Payment::PROVIDER_PAYPAL,
                'provider_livemode' => $this->gateway->isLiveMode(),
                'amount' => $lockedRequest->fee_amount,
                'status' => Payment::STATUS_PENDING,
                'expires_at' => now()->addMinutes(max(1, (int) config('payments.expires_minutes'))),
            ]);

            $order = $this->gateway->createOrder($payment, mobile: $mobile);
            $orderId = $order['id'] ?? null;
            $checkoutUrl = $this->gateway->extractApprovalUrl($order);

            if (! is_string($orderId) || ! preg_match('/\A[A-Z0-9]{10,40}\z/', $orderId)
                || ! is_string($checkoutUrl) || ! $this->gateway->isCheckoutUrl($checkoutUrl)) {
                throw ValidationException::withMessages([
                    'payment' => 'PayPal returned an unexpected checkout session. Please try again shortly.',
                ]);
            }

            $payment->update([
                'provider_reference' => $orderId,
                'checkout_url' => $checkoutUrl,
            ]);
            $pending?->update(['status' => Payment::STATUS_CANCELLED]);

            return $payment;
        });
    }

    /**
     * Apply a verified PayPal Orders v2 response (from retrieveOrder or captureOrder).
     *
     * @param  array<string, mixed>  $order
     */
    public function applyOrder(array $order): ?Payment
    {
        $orderId = $order['id'] ?? null;
        if (! is_string($orderId) || $orderId === '') {
            abort(422);
        }

        $payment = Payment::query()
            ->where('provider', Payment::PROVIDER_PAYPAL)
            ->where('provider_reference', $orderId)
            ->first();

        if ($payment === null) {
            return null;
        }

        $unit = data_get($order, 'purchase_units.0');
        abort_unless(is_array($unit), 422);

        $referenceId = $unit['reference_id'] ?? $unit['custom_id'] ?? null;
        $validIdentity = $payment->provider_livemode === $this->gateway->isLiveMode()
            && ($referenceId === null || $referenceId === $payment->public_id);

        if (! $validIdentity) {
            Log::warning('PayPal order identity did not match.', ['payment_id' => $payment->public_id]);
            abort(422);
        }

        $status = strtoupper((string) ($order['status'] ?? ''));

        if ($status === 'COMPLETED') {
            $captures = data_get($unit, 'payments.captures', []);
            if (! is_array($captures)) {
                abort(422);
            }

            foreach ($captures as $capture) {
                if (strtoupper((string) data_get($capture, 'status')) !== 'COMPLETED') {
                    continue;
                }

                $captureId = data_get($capture, 'id');
                $currency = strtoupper((string) data_get($capture, 'amount.currency_code'));
                $value = data_get($capture, 'amount.value');
                $amountMatches = is_numeric($value)
                    && (int) round(((float) $value) * 100) === $payment->amountInCentavos();

                if (! is_string($captureId) || $captureId === '' || $currency !== 'PHP' || ! $amountMatches) {
                    Log::warning('PayPal capture details did not match.', ['payment_id' => $payment->public_id]);
                    abort(422);
                }

                DB::transaction(function () use ($payment, $captureId): void {
                    $serviceRequest = ServiceRequest::query()->lockForUpdate()->findOrFail($payment->service_request_id);
                    $lockedPayment = Payment::query()->lockForUpdate()->findOrFail($payment->id);

                    if ($lockedPayment->status === Payment::STATUS_PAID) {
                        abort_unless($lockedPayment->provider_payment_id === $captureId, 409);

                        return;
                    }

                    $lockedPayment->update([
                        'status' => Payment::STATUS_PAID,
                        'paid_at' => now(),
                        'provider_payment_id' => $captureId,
                        'receipt_number' => $captureId,
                    ]);
                    $this->certificates->issue($serviceRequest, $lockedPayment);
                });

                return $payment->refresh();
            }

            return $payment->refresh();
        }

        if ($status === 'VOIDED') {
            Payment::query()
                ->whereKey($payment->id)
                ->where('status', Payment::STATUS_PENDING)
                ->update(['status' => Payment::STATUS_EXPIRED]);
        }

        return $payment->refresh();
    }

    public function synchronize(Payment $payment, bool $force = false): void
    {
        if ($payment->provider !== Payment::PROVIDER_PAYPAL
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

        $this->refreshAndCaptureIfApproved($payment);
        if ($payment->status === Payment::STATUS_PENDING && $payment->expires_at?->isPast()) {
            $this->close($payment);
        }
    }

    public function close(Payment $payment): void
    {
        if (! $this->gateway->isConfigured()) {
            throw ValidationException::withMessages([
                'payment' => 'We cannot verify the existing checkout right now. Please contact the barangay office before changing payment methods.',
            ]);
        }

        abort_unless($payment->provider_livemode === $this->gateway->isLiveMode(), 422);
        $this->refreshAndCaptureIfApproved($payment);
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

    private function refreshAndCaptureIfApproved(Payment $payment): void
    {
        $order = $this->gateway->retrieveOrder($payment);
        abort_unless(($order['id'] ?? null) === $payment->provider_reference, 422);

        if (strtoupper((string) ($order['status'] ?? '')) === 'APPROVED') {
            $order = $this->gateway->captureOrder($payment);
            abort_unless(($order['id'] ?? null) === $payment->provider_reference, 422);
        }

        $this->applyOrder($order);
        $payment->refresh();
    }
}
