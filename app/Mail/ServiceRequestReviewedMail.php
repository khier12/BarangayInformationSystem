<?php

namespace App\Mail;

use Illuminate\Bus\Queueable;
use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;
use Illuminate\Queue\SerializesModels;

class ServiceRequestReviewedMail extends Mailable
{
    use Queueable, SerializesModels;

    public function __construct(
        public string $residentName,
        public string $referenceNumber,
        public string $requestType,
        public string $documentTitle,
        public string $outcome,
        public string $statusLabel,
        public ?string $feeLabel,
        public ?string $certificateControlNumber,
        public ?int $blotterCaseId,
        public ?string $responseNote,
        public string $reviewedAt,
        public string $actionUrl,
    ) {}

    public function envelope(): Envelope
    {
        $subject = match (true) {
            $this->outcome === 'awaiting-payment' => "Request approved — proceed to payment ({$this->referenceNumber}) | Barangay Kay-Anlog",
            $this->outcome === 'declined' => "Request declined ({$this->referenceNumber}) | Barangay Kay-Anlog",
            $this->requestType === 'blotter' => "Blotter report accepted ({$this->referenceNumber}) | Barangay Kay-Anlog",
            default => "Request approved — ready for pickup ({$this->referenceNumber}) | Barangay Kay-Anlog",
        };

        return new Envelope(subject: $subject);
    }

    public function content(): Content
    {
        return new Content(
            view: 'emails.service-request-reviewed',
            text: 'emails.service-request-reviewed-text',
        );
    }
}
