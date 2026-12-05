<?php

namespace Tests\Feature;

use App\Mail\IncidentReportAlert;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Mail;
use Symfony\Component\Mailer\Exception\TransportException;
use Tests\TestCase;

class BrevoMailerTest extends TestCase
{
    public function test_brevo_mailer_sends_html_and_text_via_https_api(): void
    {
        config()->set('app.url', 'https://ka-connect.onrender.com');
        config()->set('services.brevo.key', 'test-brevo-key');
        config()->set('services.brevo.url', 'https://api.brevo.com/v3');
        config()->set('mail.from.address', 'sender@example.test');
        config()->set('mail.from.name', 'Barangay Information System');

        Http::fake([
            'https://api.brevo.com/v3/smtp/email' => Http::response([
                'messageId' => '<msg-123@brevo.test>',
            ], 201),
        ]);

        Mail::mailer('brevo')->to('resident@example.test')->send(new IncidentReportAlert(
            referenceNumber: 'INC-2026-0001',
            categoryLabel: 'Noise Complaint',
            location: 'Purok 2',
            occurredAt: 'Dec 5, 2026 7:30 PM',
            description: 'Loud music reported.',
            identityConfidential: false,
        ));

        Http::assertSent(function (Request $request): bool {
            $html = (string) ($request['htmlContent'] ?? '');

            return $request->url() === 'https://api.brevo.com/v3/smtp/email'
                && $request->hasHeader('api-key', 'test-brevo-key')
                && $request['sender']['email'] === 'sender@example.test'
                && $request['sender']['name'] === 'Barangay Information System'
                && $request['to'][0]['email'] === 'resident@example.test'
                && str_contains((string) $request['subject'], 'INC-2026-0001')
                && str_contains($html, 'https://ka-connect.onrender.com/images/Logo_kay-anlog.jpg')
                && ! str_contains($html, 'src="cid:')
                && ! array_key_exists('attachment', $request->data())
                && is_string($request['textContent'] ?? null);
        });
    }

    public function test_brevo_mailer_throws_transport_exception_on_api_error(): void
    {
        config()->set('services.brevo.key', 'bad-key');
        config()->set('services.brevo.url', 'https://api.brevo.com/v3');
        config()->set('mail.from.address', 'sender@example.test');

        Http::fake([
            'https://api.brevo.com/v3/smtp/email' => Http::response([
                'code' => 'unauthorized',
                'message' => 'Key not found',
            ], 401),
        ]);

        $this->expectException(TransportException::class);
        $this->expectExceptionMessage('authentication failed');

        Mail::mailer('brevo')->raw('Test message', function ($message): void {
            $message->to('resident@example.test')->subject('Test');
        });
    }
}
