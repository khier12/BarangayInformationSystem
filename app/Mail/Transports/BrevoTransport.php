<?php

namespace App\Mail\Transports;

use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\Http;
use Symfony\Component\Mailer\Exception\TransportException;
use Symfony\Component\Mailer\SentMessage;
use Symfony\Component\Mailer\Transport\AbstractTransport;
use Symfony\Component\Mime\Address;
use Symfony\Component\Mime\MessageConverter;

class BrevoTransport extends AbstractTransport
{
    public function __construct(
        private readonly string $apiKey,
        private readonly string $baseUrl = 'https://api.brevo.com/v3',
    ) {
        parent::__construct();
    }

    protected function doSend(SentMessage $message): void
    {
        $apiKey = trim($this->apiKey);
        if ($apiKey === '') {
            throw new TransportException('Brevo API key authentication is not configured.');
        }

        $email = MessageConverter::toEmail($message->getOriginalMessage());
        $from = $email->getFrom()[0] ?? null;

        if (! $from instanceof Address) {
            throw new TransportException('Brevo email requires a From address.');
        }

        $payload = [
            'sender' => $this->formatAddress($from),
            'to' => array_map($this->formatAddress(...), $email->getTo()),
            'subject' => (string) $email->getSubject(),
        ];

        $cc = $email->getCc();
        if ($cc !== []) {
            $payload['cc'] = array_map($this->formatAddress(...), $cc);
        }

        $bcc = $email->getBcc();
        if ($bcc !== []) {
            $payload['bcc'] = array_map($this->formatAddress(...), $bcc);
        }

        $replyTo = $email->getReplyTo()[0] ?? null;
        if ($replyTo instanceof Address) {
            $payload['replyTo'] = $this->formatAddress($replyTo);
        }

        $htmlBody = $email->getHtmlBody();
        if (is_string($htmlBody) && $htmlBody !== '') {
            $payload['htmlContent'] = $htmlBody;
        }

        $textBody = $email->getTextBody();
        if (is_string($textBody) && $textBody !== '') {
            $payload['textContent'] = $textBody;
        }

        $attachments = [];
        foreach ($email->getAttachments() as $attachment) {
            $attachments[] = [
                'name' => $attachment->getFilename() ?: 'attachment',
                'content' => base64_encode($attachment->bodyToString()),
            ];
        }
        if ($attachments !== []) {
            $payload['attachment'] = $attachments;
        }

        try {
            $response = Http::withHeaders([
                'api-key' => $apiKey,
                'accept' => 'application/json',
            ])
                ->asJson()
                ->connectTimeout(5)
                ->timeout(15)
                ->withOptions(['allow_redirects' => false])
                ->post(rtrim($this->baseUrl, '/').'/smtp/email', $payload);
        } catch (ConnectionException $exception) {
            throw new TransportException('Unable to establish connection to Brevo email API.', 0, $exception);
        }

        if (! $response->successful()) {
            $detail = (string) ($response->json('message') ?? $response->reason());
            $prefix = in_array($response->status(), [401, 403], true)
                ? 'Brevo email authentication failed'
                : 'Brevo email API request failed';

            throw new TransportException(sprintf('%s (HTTP %d): %s', $prefix, $response->status(), $detail));
        }

        $messageId = $response->json('messageId');
        if (is_string($messageId) && $messageId !== '') {
            $message->getOriginalMessage()->getHeaders()->addTextHeader('X-Brevo-Message-Id', $messageId);
        }
    }

    /**
     * @return array{email: string, name?: string}
     */
    private function formatAddress(Address $address): array
    {
        $formatted = ['email' => $address->getAddress()];
        if ($address->getName() !== '') {
            $formatted['name'] = $address->getName();
        }

        return $formatted;
    }

    public function __toString(): string
    {
        return 'brevo';
    }
}
