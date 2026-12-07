@props([
    'serviceRequest',
    'onlinePaymentAvailable',
    'mayaPaymentAvailable' => null,
    'paypalPaymentAvailable' => null,
])

@php
    $latestPayment = $serviceRequest->latestPayment;
    $mayaAvailable = $mayaPaymentAvailable ?? $onlinePaymentAvailable;
    $paypalAvailable = $paypalPaymentAvailable ?? $onlinePaymentAvailable;
    $isPendingOnline = $latestPayment?->isOnline() && $latestPayment->status === \App\Models\Payment::STATUS_PENDING;
    $isPendingMaya = $latestPayment?->provider === \App\Models\Payment::PROVIDER_MAYA && $latestPayment->status === \App\Models\Payment::STATUS_PENDING;
    $isPendingCash = $latestPayment?->provider === \App\Models\Payment::PROVIDER_CASH && $latestPayment->status === \App\Models\Payment::STATUS_PENDING;
@endphp

<section class="resident-card payment-card" aria-labelledby="payment-title">
    <div class="resident-detail-heading">
        <span class="resident-section-icon"><i data-lucide="landmark" aria-hidden="true"></i></span>
        <div>
            <h2 id="payment-title">Payment</h2>
            <p>Pay online via Maya / QRPh, PayPal, or cash at the barangay hall.</p>
        </div>
    </div>
    @error('payment')
        <div class="resident-alert resident-alert-warning" role="alert"><i data-lucide="info" aria-hidden="true"></i><span>{{ $message }}</span></div>
    @enderror

    @if ($isPendingOnline)
        @php
            $activeProvider = $latestPayment->provider;
            $activeProviderLabel = $latestPayment->providerLabel();
            $activeProviderAvailable = $isPendingMaya ? $mayaAvailable : $paypalAvailable;
            $alternateProvider = $isPendingMaya ? \App\Models\Payment::PROVIDER_PAYPAL : \App\Models\Payment::PROVIDER_MAYA;
            $alternateAvailable = $isPendingMaya ? $paypalAvailable : $mayaAvailable;
            $alternateLabel = $isPendingMaya ? 'PayPal' : 'Maya / QRPh';
            $alternateIcon = $isPendingMaya ? 'credit-card' : 'qr-code';
        @endphp
        <div class="payment-active" data-payment-monitor data-status-url="{{ route('account.payments.status', $latestPayment) }}">
            <span class="payment-checkout-icon"><i data-lucide="{{ $isPendingMaya ? 'qr-code' : 'credit-card' }}" aria-hidden="true"></i></span>
            <div class="payment-copy">
                <span class="payment-label"><i data-lucide="shield-check" aria-hidden="true"></i> {{ strtoupper($activeProviderLabel) }} PAYMENT</span>
                <strong>₱{{ number_format((float) $latestPayment->amount, 2) }}</strong>
                <p>
                    @if ($isPendingMaya)
                        Open Maya Checkout to pay via QRPh (GCash, Maya, BPI, BDO), Maya Wallet, or debit/credit card. Your certificate is issued automatically once confirmed.
                    @else
                        Open PayPal checkout to complete your payment securely with your PayPal balance or debit/credit card. Your certificate is issued automatically once confirmed.
                    @endif
                </p>
                <span class="payment-live-status" data-payment-status role="status" aria-live="polite">Waiting for payment confirmation…</span>
                <small>Checkout available until {{ $latestPayment->expires_at?->timezone('Asia/Manila')->format('M j, Y \a\t g:i A') }}.</small>
                <form method="POST" action="{{ route('account.requests.payment.store', $serviceRequest) }}">
                    @csrf
                    <input type="hidden" name="provider" value="{{ $activeProvider }}">
                    <button type="submit" class="resident-button resident-button-primary" @disabled(! $activeProviderAvailable)><i data-lucide="external-link" aria-hidden="true"></i> Continue to {{ $activeProviderLabel }}</button>
                </form>
            </div>
        </div>
        <div class="payment-method-switch">
            @if ($alternateAvailable)
                <form method="POST" action="{{ route('account.requests.payment.store', $serviceRequest) }}">
                    @csrf
                    <input type="hidden" name="provider" value="{{ $alternateProvider }}">
                    <button type="submit" class="resident-button resident-button-outline"><i data-lucide="{{ $alternateIcon }}" aria-hidden="true"></i> Switch to {{ $alternateLabel }}</button>
                </form>
            @endif
            <form method="POST" action="{{ route('account.requests.cash-payment.store', $serviceRequest) }}">
                @csrf
                <button type="submit" class="resident-button resident-button-outline"><i data-lucide="landmark" aria-hidden="true"></i> Pay cash instead</button>
            </form>
        </div>
    @elseif ($isPendingCash)
        <div class="cash-payment-card" data-payment-monitor data-status-url="{{ route('account.payments.status', $latestPayment) }}">
            <span class="cash-payment-icon"><i data-lucide="landmark" aria-hidden="true"></i></span>
            <div>
                <span class="payment-label"><i data-lucide="check" aria-hidden="true"></i> CASH PAYMENT</span>
                <strong>₱{{ number_format((float) $latestPayment->amount, 2) }}</strong>
                <p>Pay at the barangay hall and present request <b>#{{ str_pad($serviceRequest->id, 5, '0', STR_PAD_LEFT) }}</b>. Staff will record the receipt and confirm your payment.</p>
                <span class="payment-live-status" data-payment-status role="status" aria-live="polite">Waiting for staff confirmation…</span>
            </div>
        </div>
        <div class="payment-method-switch">
            @if ($mayaAvailable)
                <form method="POST" action="{{ route('account.requests.payment.store', $serviceRequest) }}">
                    @csrf
                    <input type="hidden" name="provider" value="{{ \App\Models\Payment::PROVIDER_MAYA }}">
                    <button type="submit" class="resident-button resident-button-outline"><i data-lucide="qr-code" aria-hidden="true"></i> Switch to Maya / QRPh</button>
                </form>
            @endif
            <form method="POST" action="{{ route('account.requests.payment.store', $serviceRequest) }}">
                @csrf
                <input type="hidden" name="provider" value="{{ \App\Models\Payment::PROVIDER_PAYPAL }}">
                <button type="submit" class="resident-button resident-button-outline" @disabled(! $paypalAvailable)><i data-lucide="credit-card" aria-hidden="true"></i> Switch to PayPal</button>
            </form>
        </div>
    @else
        @if ($latestPayment?->status === \App\Models\Payment::STATUS_EXPIRED)
            <div class="payment-expired"><i data-lucide="clock" aria-hidden="true"></i><span>The previous checkout expired. Start a new Maya / QRPh or PayPal payment, or choose cash at the barangay hall.</span></div>
        @endif
        <div class="payment-method-intro"><strong>Amount due: ₱{{ number_format((float) $serviceRequest->fee_amount, 2) }}</strong><p>Choose how you want to pay.</p></div>
        <div class="payment-method-choices">
            <x-payment-method-option
                :action="route('account.requests.payment.store', $serviceRequest)"
                :provider="\App\Models\Payment::PROVIDER_MAYA"
                icon="qr-code"
                title="Pay with Maya / QRPh"
                description="Pay via QRPh (GCash, Maya, BPI, BDO), Maya Wallet, or card."
                :disabled="! $mayaAvailable"
            />
            <x-payment-method-option
                :action="route('account.requests.payment.store', $serviceRequest)"
                :provider="\App\Models\Payment::PROVIDER_PAYPAL"
                icon="credit-card"
                title="Pay Online via PayPal"
                description="Pay securely using your PayPal account or debit/credit card."
                :disabled="! $paypalAvailable"
            />
            <x-payment-method-option
                :action="route('account.requests.cash-payment.store', $serviceRequest)"
                icon="landmark"
                title="Cash at Barangay Hall"
                description="Pay in person and let staff record your receipt."
            />
        </div>
    @endif
    @if (! $onlinePaymentAvailable)
        <p class="payment-unavailable"><i data-lucide="info" aria-hidden="true"></i> Online payment is not available yet. You can pay cash at the barangay hall.</p>
    @endif
</section>
