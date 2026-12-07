<?php

namespace App\Support;

use App\Jobs\SendResidentPushNotification;
use App\Models\Certificate;
use App\Models\Payment;
use App\Models\ServiceRequest;

class CertificateIssuance
{
    public function issue(ServiceRequest $serviceRequest, Payment $payment): void
    {
        if ($serviceRequest->certificate_id !== null
            || $serviceRequest->status !== ServiceRequest::STATUS_AWAITING_PAYMENT) {
            return;
        }

        $certificate = Certificate::create([
            'resident_id' => $serviceRequest->resident_id,
            'certificate_type' => $serviceRequest->certificate_type,
            'purpose' => $serviceRequest->purpose,
            'fee' => $payment->amount,
            'date_issued' => today(),
        ]);

        $serviceRequest->update([
            'status' => ServiceRequest::STATUS_COMPLETED,
            'certificate_id' => $certificate->id,
        ]);

        $residentUserId = $serviceRequest->resident()->with('user:id,resident_id')->first()?->user?->id;
        if ($residentUserId !== null) {
            $docType = $serviceRequest->certificate_type ?: 'Barangay Certificate';
            SendResidentPushNotification::dispatch(
                userId: $residentUserId,
                title: 'Payment Confirmed — Ready for Pickup',
                body: "Your {$docType} (#{$serviceRequest->referenceCode()}) is issued! Present your Digital QR Pass at Window 2.",
                data: [
                    'type' => 'certificate_issued',
                    'request_id' => $serviceRequest->id,
                    'certificate_id' => $certificate->id,
                ],
            )->onConnection(app()->runningInConsole() ? 'sync' : 'deferred')->afterCommit();
        }
    }
}
