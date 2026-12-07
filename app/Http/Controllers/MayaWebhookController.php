<?php

namespace App\Http\Controllers;

use App\Http\MayaPayments;
use App\Models\Payment;
use Illuminate\Http\Request;
use JsonException;
use Symfony\Component\HttpFoundation\Response;

class MayaWebhookController extends Controller
{
    public function __invoke(Request $request, MayaPayments $mayaPayments): Response
    {
        $body = $request->getContent();
        abort_if(strlen($body) > 1048576, 413);

        try {
            $event = json_decode($body, true, 64, JSON_THROW_ON_ERROR);
        } catch (JsonException) {
            abort(400);
        }

        abort_unless(is_array($event), 400);

        $checkoutId = $event['id'] ?? null;
        if (is_string($checkoutId) && $checkoutId !== '') {
            $payment = Payment::query()
                ->where('provider', Payment::PROVIDER_MAYA)
                ->where('provider_reference', $checkoutId)
                ->first();

            if ($payment !== null) {
                // Zero-trust verification: re-query Maya Checkout API directly with Secret Key.
                $mayaPayments->synchronize($payment, force: true);
            }
        }

        return response()->json(['received' => true]);
    }
}
