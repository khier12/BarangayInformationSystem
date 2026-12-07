<?php

namespace App\Jobs;

use App\Mail\ServiceRequestReviewedMail;
use App\Models\ServiceRequest;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;
use Throwable;

class SendServiceRequestReviewNotification implements ShouldQueue
{
    use Queueable;

    public int $tries = 1;

    public function __construct(
        public int $serviceRequestId,
        public string $outcome,
    ) {}

    public function handle(): void
    {
        $serviceRequest = ServiceRequest::query()
            ->with(['resident.user', 'certificate', 'blotter'])
            ->find($this->serviceRequestId);

        if ($serviceRequest === null || $serviceRequest->status === ServiceRequest::STATUS_PENDING) {
            return;
        }

        $residentUser = $serviceRequest->resident?->user;
        $recipientEmail = trim((string) ($residentUser?->email ?? ''));

        if ($recipientEmail === '') {
            return;
        }

        $residentName = $serviceRequest->resident?->full_name
            ?: ($residentUser?->name ?: 'Resident');
        $isCertificate = $serviceRequest->type === ServiceRequest::TYPE_CERTIFICATE;
        $documentTitle = $isCertificate
            ? ($serviceRequest->certificate_type ?? 'Barangay Certificate')
            : 'Blotter Report';

        $feeLabel = null;
        if ($isCertificate) {
            $feeAmount = (float) ($serviceRequest->fee_amount ?? 0);
            $feeLabel = $feeAmount > 0 ? '₱'.number_format($feeAmount, 2) : 'Free';
        }

        $statusLabel = match (true) {
            $this->outcome === 'awaiting-payment' => 'Approved — Awaiting Payment',
            $this->outcome === 'declined' => 'Declined',
            ! $isCertificate => 'Accepted for Mediation',
            default => 'Approved — Ready for Pickup',
        };

        $reviewedAt = ($serviceRequest->reviewed_at ?? now())
            ->timezone('Asia/Manila')
            ->format('M j, Y · g:i A');

        try {
            Mail::to($recipientEmail)->send(new ServiceRequestReviewedMail(
                residentName: $residentName,
                referenceNumber: $serviceRequest->referenceCode(),
                requestType: $serviceRequest->type,
                documentTitle: $documentTitle,
                outcome: $this->outcome,
                statusLabel: $statusLabel,
                feeLabel: $feeLabel,
                certificateControlNumber: $serviceRequest->certificate?->controlNumber(),
                blotterCaseId: $serviceRequest->blotter_id,
                responseNote: filled($serviceRequest->response_note) ? $serviceRequest->response_note : null,
                reviewedAt: $reviewedAt,
                actionUrl: route('account.requests.show', $serviceRequest),
            ));
        } catch (Throwable $exception) {
            Log::warning('Resident service request review email notification failed.', [
                'service_request_id' => $serviceRequest->id,
                'reference_number' => $serviceRequest->referenceCode(),
                'outcome' => $this->outcome,
                'exception' => $exception::class,
                'message' => $exception->getMessage(),
            ]);
        }
    }
}
