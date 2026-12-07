@php
    $isFailed = (bool) ($failed ?? false);
    $providerName = $payment->providerLabel();
    $appReturnQuery = http_build_query([
        'request_id' => $payment->serviceRequest->id,
        'status' => $cancelled ? 'cancelled' : ($isFailed ? 'failed' : $payment->status),
    ]);
    $appReturnUrl = 'kaconnect://payment-return?'.$appReturnQuery;
@endphp
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>{{ $confirmed ? 'Payment Confirmed' : ($cancelled ? 'Payment Cancelled' : ($isFailed ? 'Payment Unsuccessful' : 'Payment Processing')) }} | Kay-Anlog Connect</title>
    <style>
        body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; background: #f8faf7; color: #1e3a29; margin: 0; min-height: 100vh; display: flex; align-items: center; justify-content: center; padding: 24px; }
        .card { background: #ffffff; border: 1px solid #e1e7de; border-radius: 20px; max-width: 420px; width: 100%; padding: 28px 24px; text-align: center; box-shadow: 0 10px 28px rgba(12, 48, 42, 0.08); }
        .badge { width: 64px; height: 64px; border-radius: 999px; margin: 0 auto 16px; display: flex; align-items: center; justify-content: center; font-size: 28px; font-weight: 800; }
        .ok { background: #eaf5eb; color: #236539; }
        .warn { background: #fff2d5; color: #74500b; }
        h1 { font-size: 22px; margin: 0 0 8px; color: #1e3a29; }
        p { font-size: 14px; line-height: 1.5; color: #556658; margin: 0 0 18px; }
        .meta { background: #f8faf7; border: 1px solid #e1e7de; border-radius: 12px; padding: 12px 14px; font-size: 13px; text-align: left; margin-bottom: 20px; }
        .meta div { display: flex; justify-content: space-between; gap: 12px; padding: 4px 0; }
        .meta span { color: #556658; }
        .meta strong { color: #1e3a29; text-align: right; }
        .btn { display: inline-block; width: 100%; box-sizing: border-box; background: #276747; color: #ffffff; border: none; cursor: pointer; text-decoration: none; font-weight: 700; font-size: 15px; padding: 14px 18px; border-radius: 12px; }
        .btn:hover { background: #1e5238; }
        .secondary-link { display: inline-block; margin-top: 14px; font-size: 13px; font-weight: 600; color: #276747; text-decoration: none; }
        .secondary-link:hover { text-decoration: underline; }
        .hint { display: none; margin-top: 12px; padding: 10px 12px; border-radius: 10px; background: #eaf5eb; color: #236539; font-size: 12.5px; font-weight: 600; line-height: 1.45; }
    </style>
</head>
<body>
    <div class="card">
        <div class="badge {{ $confirmed ? 'ok' : 'warn' }}">{{ $confirmed ? '✓' : '!' }}</div>
        <h1>{{ $confirmed ? 'Payment Confirmed!' : ($cancelled ? 'Checkout Cancelled' : ($isFailed ? 'Payment Unsuccessful' : 'Payment Processing')) }}</h1>
        <p>
            @if ($confirmed)
                Your {{ $providerName }} payment has been verified and your official Barangay Kay-Anlog certificate has been issued. Returning you to Kay-Anlog Connect...
            @elseif ($cancelled)
                No charge was captured. Returning you to Kay-Anlog Connect so you can retry {{ $providerName }} or switch to another payment method.
            @elseif ($isFailed)
                Your {{ $providerName }} payment did not complete. Return to Kay-Anlog Connect to try again or choose another payment method.
            @else
                We are waiting for {{ $providerName }} to finalize your payment. Return to Kay-Anlog Connect and refresh to see your updated status.
            @endif
        </p>
        <div class="meta">
            <div><span>Request</span><strong>#{{ str_pad((string) $payment->serviceRequest->id, 5, '0', STR_PAD_LEFT) }}</strong></div>
            <div><span>Document</span><strong>{{ $payment->serviceRequest->certificate_type }}</strong></div>
            <div><span>Method</span><strong>{{ $providerName }}</strong></div>
            <div><span>Amount</span><strong>₱{{ number_format((float) $payment->amount, 2) }}</strong></div>
            @if ($payment->receipt_number)
                <div><span>{{ $providerName }} Receipt</span><strong>{{ $payment->receipt_number }}</strong></div>
            @endif
            <div><span>Status</span><strong>{{ ucfirst($payment->status) }}</strong></div>
        </div>
        <a href="{{ $appReturnUrl }}" id="return-app-btn" class="btn">Return to Kay-Anlog Connect</a>
        <div id="close-hint" class="hint">If the app did not open automatically, tap the button above or switch back to Kay-Anlog Connect.</div>
        <a href="{{ route('account.requests.show', $payment->serviceRequest) }}" class="secondary-link">View Request in Web Portal</a>
    </div>
    <script>
        (function () {
            var appUrl = @json($appReturnUrl);
            var hintEl = document.getElementById('close-hint');
            var returnBtn = document.getElementById('return-app-btn');
            var isAndroid = /\bAndroid\b/i.test(navigator.userAgent || '');

            function showHintIfStillHere() {
                setTimeout(function () {
                    if (document.visibilityState !== 'hidden') {
                        hintEl.style.display = 'block';
                    }
                }, 1100);
            }

            returnBtn.addEventListener('click', function () {
                showHintIfStillHere();
            });

            if (isAndroid) {
                setTimeout(function () {
                    window.location.href = appUrl;
                    showHintIfStillHere();
                }, 350);
            }
        })();
    </script>
</body>
</html>
