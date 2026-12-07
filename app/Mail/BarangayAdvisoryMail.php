<?php

namespace App\Mail;

use Illuminate\Bus\Queueable;
use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;
use Illuminate\Queue\SerializesModels;

class BarangayAdvisoryMail extends Mailable
{
    use Queueable, SerializesModels;

    public function __construct(
        public string $residentName,
        public string $title,
        public string $categoryLabel,
        public string $severity,
        public string $severityLabel,
        public string $bodyMessage,
        public ?string $affectedScope,
        public ?string $sourceLabel,
        public string $publishedAt,
        public string $portalUrl,
    ) {}

    public function envelope(): Envelope
    {
        $prefix = $this->severity === 'danger' ? '[URGENT] ' : '[Advisory] ';

        return new Envelope(
            subject: "{$prefix}{$this->title} | Barangay Kay-Anlog",
        );
    }

    public function content(): Content
    {
        return new Content(
            view: 'emails.barangay-advisory',
            text: 'emails.barangay-advisory-text',
        );
    }
}
