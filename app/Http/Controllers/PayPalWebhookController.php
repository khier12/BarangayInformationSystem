<?php

namespace App\Http\Controllers;

use App\Http\PayPal;
use App\Http\PayPalPayments;
use App\Models\Payment;
use Illuminate\Http\Request;
use JsonException;
use Symfony\Component\HttpFoundation\Response;

class PayPalWebhookController extends Controller
{
    public function __invoke(Request $request, PayPal $gateway, PayPalPayments $payments): Response
    {
        $body = $request->getContent();
        abort_if(strlen($body) > 1048576, 413);

        try {
            $event = json_decode($body, true, 64, JSON_THROW_ON_ERROR);
        } catch (JsonException) {
            abort(400);
        }

        abort_unless(is_array($event), 400);

        $headers = [
            'paypal-transmission-id' => (string) $request->header('PayPal-Transmission-Id'),
            'paypal-transmission-time' => (string) $request->header('PayPal-Transmission-Time'),
            'paypal-cert-url' => (string) $request->header('PayPal-Cert-Url'),
            'paypal-auth-algo' => (string) $request->header('PayPal-Auth-Algo'),
            'paypal-transmission-sig' => (string) $request->header('PayPal-Transmission-Sig'),
        ];

        abort_unless($gateway->verifyWebhookSignature($headers, $event), 401);

        $eventType = strtoupper((string) ($event['event_type'] ?? ''));
        if (! in_array($eventType, ['CHECKOUT.ORDER.APPROVED', 'PAYMENT.CAPTURE.COMPLETED'], true)) {
            return response()->json(['received' => true]);
        }

        $orderId = data_get($event, 'resource.supplementary_data.related_ids.order_id')
            ?? data_get($event, 'resource.id');

        if (is_string($orderId) && $orderId !== '') {
            $payment = Payment::query()
                ->where('provider', Payment::PROVIDER_PAYPAL)
                ->where('provider_reference', $orderId)
                ->first();

            if ($payment !== null) {
                $payments->synchronize($payment, force: true);
            }
        }

        return response()->json(['received' => true]);
    }
}
