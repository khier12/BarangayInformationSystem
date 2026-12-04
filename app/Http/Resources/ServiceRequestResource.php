<?php

namespace App\Http\Resources;

use App\Models\ServiceRequest;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class ServiceRequestResource extends JsonResource
{
    /**
     * Transform the service request into an API-ready array.
     *
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $year = $this->created_at?->timezone('Asia/Manila')->format('Y') ?? now('Asia/Manila')->format('Y');
        $prefix = $this->type === ServiceRequest::TYPE_BLOTTER ? 'BLT' : 'REQ';
        $referenceNumber = $prefix.'-'.$year.'-'.str_pad((string) $this->id, 4, '0', STR_PAD_LEFT);

        $latestPayment = $this->relationLoaded('latestPayment') ? $this->latestPayment : null;
        $certificate = $this->relationLoaded('certificate') ? $this->certificate : null;
        $blotter = $this->relationLoaded('blotter') ? $this->blotter : null;

        $step = match ($this->status) {
            ServiceRequest::STATUS_PENDING => 1,
            ServiceRequest::STATUS_AWAITING_PAYMENT => 2,
            ServiceRequest::STATUS_COMPLETED => $this->type === ServiceRequest::TYPE_BLOTTER && $blotter !== null
                ? (in_array($blotter->status, [\App\Models\Blotter::STATUS_SETTLED, \App\Models\Blotter::STATUS_DISMISSED], true) ? 3 : 2)
                : 3,
            default => 1,
        };

        return [
            'id' => $this->id,
            'reference_number' => $referenceNumber,
            'type' => $this->type,
            'title' => $this->type === ServiceRequest::TYPE_CERTIFICATE
                ? ($this->certificate_type ?? 'Barangay Certificate')
                : 'Blotter / Mediation Request',
            'certificate_type' => $this->certificate_type,
            'purpose' => $this->purpose,
            'fee_amount' => $this->fee_amount !== null ? (float) $this->fee_amount : 0.0,
            'fee_label' => $this->fee_amount !== null && (float) $this->fee_amount > 0
                ? '₱'.number_format((float) $this->fee_amount, 2)
                : 'Free',
            'respondent' => $this->respondent,
            'incident' => $this->incident,
            'incident_date' => $this->incident_date?->toDateString(),
            'status' => $this->status,
            'progress_step' => $step,
            'response_note' => $this->response_note,
            'reviewed_at' => $this->reviewed_at?->toIso8601String(),
            'created_at' => $this->created_at?->toIso8601String(),
            'updated_at' => $this->updated_at?->toIso8601String(),
            'qr_payload' => "KAY-ANLOG-CONNECT|{$referenceNumber}|REQ_ID:{$this->id}|STATUS:{$this->status}",
            'latest_payment' => $latestPayment !== null ? [
                'public_id' => $latestPayment->public_id,
                'provider' => $latestPayment->provider,
                'amount' => (float) $latestPayment->amount,
                'status' => $latestPayment->status,
                'receipt_number' => $latestPayment->receipt_number,
                'checkout_url' => $latestPayment->checkout_url,
                'paid_at' => $latestPayment->paid_at?->toIso8601String(),
                'expires_at' => $latestPayment->expires_at?->toIso8601String(),
            ] : null,
            'certificate' => $certificate !== null ? [
                'id' => $certificate->id,
                'control_number' => $certificate->controlNumber(),
                'certificate_type' => $certificate->certificate_type,
                'date_issued' => $certificate->date_issued?->toDateString(),
                'is_released' => $certificate->isReleased(),
                'released_at' => $certificate->released_at?->toIso8601String(),
                'claimed_by' => $certificate->claimed_by,
                'print_count' => $certificate->print_count,
            ] : null,
            'blotter' => $blotter !== null ? [
                'id' => $blotter->id,
                'status' => $blotter->status,
                'status_label' => $blotter->statusLabel(),
                'hearing_at' => $blotter->hearing_at?->toIso8601String(),
                'updates' => $blotter->relationLoaded('updates')
                    ? $blotter->updates->map(fn ($u): array => [
                        'id' => $u->id,
                        'status' => $u->status,
                        'message' => $u->message,
                        'created_at' => $u->created_at?->toIso8601String(),
                    ])->values()->all()
                    : [],
            ] : null,
        ];
    }
}
