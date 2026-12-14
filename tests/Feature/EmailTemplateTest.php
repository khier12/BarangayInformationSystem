<?php

namespace Tests\Feature;

use App\Mail\IncidentReportAlert;
use App\Mail\ServiceRequestReviewedMail;
use App\Models\User;
use Illuminate\Support\Facades\Mail;
use Tests\TestCase;

class EmailTemplateTest extends TestCase
{
    public function test_password_reset_email_has_a_working_link_expiry_and_embedded_branding_in_both_formats(): void
    {
        config()->set('mail.default', 'array');
        config()->set('auth.passwords.users.expire', 45);
        $user = User::factory()->make(['name' => 'Ana <strong>Santos</strong>']);
        $token = 'sample-reset-token';

        $user->sendPasswordResetNotification($token);

        $email = Mail::mailer('array')->getSymfonyTransport()->messages()->sole()->getOriginalMessage();
        $resetUrl = route('password.reset', ['token' => $token, 'email' => $user->email]);
        $this->assertSame('Reset your password | Barangay Kay-Anlog', $email->getSubject());
        $this->assertSame($user->email, $email->getTo()[0]->getAddress());
        $this->assertStringContainsString('Hello '.e($user->name), $email->getHtmlBody());
        $this->assertStringNotContainsString('<strong>Santos</strong>', $email->getHtmlBody());
        $this->assertStringContainsString('href="'.e($resetUrl).'"', $email->getHtmlBody());
        $this->assertStringContainsString('This link expires in 45 minutes.', $email->getHtmlBody());
        $this->assertStringContainsString('#276747', $email->getHtmlBody());
        $this->assertStringContainsString('src="cid:', $email->getHtmlBody());
        $this->assertCount(1, $email->getAttachments());
        $this->assertSame('inline', $email->getAttachments()[0]->getDisposition());
        $this->assertStringContainsString('Hello '.$user->name, $email->getTextBody());
        $this->assertStringContainsString($resetUrl, $email->getTextBody());
        $this->assertStringContainsString('This link expires in 45 minutes.', $email->getTextBody());
        $this->assertStringNotContainsString('<table', $email->getTextBody());
    }

    public function test_incident_alert_includes_details_privacy_notice_and_embedded_branding_in_both_formats(): void
    {
        config()->set('mail.default', 'array');
        $mail = new IncidentReportAlert(
            referenceNumber: 'INC-2026-000123',
            categoryLabel: 'Noise Complaint',
            location: 'Purok 3 & covered court',
            occurredAt: 'Oct 1, 2026 9:30 PM',
            description: "Loud music near the court.\nPlease send the duty team.",
            identityConfidential: true,
            teamLabel: 'Barangay Tanod / Peace & Order',
            urgencyLevel: 'high',
            urgencyReason: 'Late-night loud disturbance affecting nearby households.',
            sceneSummary: 'A crowd with loudspeakers is gathered beside the covered court.',
            suggestedFirstAction: 'Dispatch duty Tanod patrol to verify and request volume reduction.',
            photoMatchesReport: true,
            matchNote: 'Photo matches the reported noise gathering.',
            evidenceNote: 'Photo attached (AI verified — matches report)',
        );

        Mail::to('duty@example.test')->send($mail);

        $email = Mail::mailer('array')->getSymfonyTransport()->messages()->sole()->getOriginalMessage();
        $this->assertSame('[HIGH] Incident report INC-2026-000123 | Barangay Kay-Anlog', $email->getSubject());
        $this->assertStringContainsString('#123c35', $email->getHtmlBody());
        $this->assertStringContainsString('src="cid:', $email->getHtmlBody());
        $this->assertCount(1, $email->getAttachments());
        $this->assertSame('inline', $email->getAttachments()[0]->getDisposition());
        $this->assertStringContainsString('Confidential report', $email->getHtmlBody());
        $this->assertStringContainsString('CONFIDENTIAL REPORT', $email->getTextBody());
        $this->assertStringContainsString('Loud music near the court.<br', $email->getHtmlBody());
        $this->assertStringNotContainsString('Open incident reports', $email->getHtmlBody());
        $this->assertStringNotContainsString('Open incident reports', $email->getTextBody());
        $this->assertStringNotContainsString(route('incident-reports.index'), $email->getHtmlBody());
        $this->assertStringNotContainsString(route('incident-reports.index'), $email->getTextBody());

        foreach ([
            $mail->referenceNumber,
            'HIGH',
            $mail->teamLabel,
            $mail->categoryLabel,
            $mail->location,
            $mail->occurredAt,
            $mail->sceneSummary,
            $mail->suggestedFirstAction,
        ] as $detail) {
            $this->assertStringContainsString(e((string) $detail), $email->getHtmlBody());
            $this->assertStringContainsString((string) $detail, $email->getTextBody());
        }

        $this->assertStringContainsString($mail->description, $email->getTextBody());
        $this->assertStringNotContainsString('<table', $email->getTextBody());
    }

    public function test_incident_alert_omits_the_confidential_notice_when_it_was_not_requested(): void
    {
        $mail = new IncidentReportAlert(
            'INC-2026-000124',
            'Noise Complaint',
            'Purok 3',
            'Oct 1, 2026 9:30 PM',
            'Loud music near the court.',
            false,
        );

        $mail->assertDontSeeInHtml('Confidential report');
        $mail->assertDontSeeInText('CONFIDENTIAL REPORT');
        $mail->assertSeeInHtml('Resident identity and attachments are not included in this email.');
    }

    public function test_incident_alert_escapes_resident_content_in_html_and_preserves_it_in_plain_text(): void
    {
        $location = '<img src=x onerror=alert(1)> & Purok 3';
        $description = '<script>alert("incident")</script>';
        $mail = new IncidentReportAlert(
            'INC-2026-000125',
            'Noise Complaint',
            $location,
            'Oct 1, 2026 9:30 PM',
            $description,
            false,
        );

        $mail->assertSeeInHtml($location);
        $mail->assertDontSeeInHtml($location, false);
        $mail->assertSeeInHtml($description);
        $mail->assertDontSeeInHtml($description, false);
        $mail->assertSeeInText($location);
        $mail->assertSeeInText($description);
    }

    public function test_service_request_reviewed_email_renders_branded_html_and_plain_text_and_escapes_staff_notes(): void
    {
        config()->set('mail.default', 'array');
        $staffNote = '<script>alert("xss")</script> Bring valid ID & receipt.';
        $actionUrl = 'https://ka-connect.onrender.com/account/requests/42';

        $mail = new ServiceRequestReviewedMail(
            residentName: 'Kiervin P. Dixon',
            referenceNumber: 'REQ-2026-0042',
            requestType: 'certificate',
            documentTitle: 'Barangay Clearance',
            outcome: 'awaiting-payment',
            statusLabel: 'Approved — Awaiting Payment',
            feeLabel: '₱50.00',
            certificateControlNumber: null,
            blotterCaseId: null,
            responseNote: $staffNote,
            reviewedAt: 'Dec 7, 2026 · 8:15 AM',
            actionUrl: $actionUrl,
        );

        Mail::to('resident@example.test')->send($mail);

        $email = Mail::mailer('array')->getSymfonyTransport()->messages()->sole()->getOriginalMessage();
        $this->assertSame('Request approved — proceed to payment (REQ-2026-0042) | Barangay Kay-Anlog', $email->getSubject());
        $this->assertStringContainsString('#123c35', $email->getHtmlBody());
        $this->assertStringContainsString('#276747', $email->getHtmlBody());
        $this->assertStringContainsString('src="cid:', $email->getHtmlBody());
        $this->assertCount(1, $email->getAttachments());
        $this->assertSame('inline', $email->getAttachments()[0]->getDisposition());
        $this->assertStringContainsString('Proceed to payment', $email->getHtmlBody());
        $this->assertStringContainsString('₱50.00', $email->getHtmlBody());
        $this->assertStringContainsString(e($staffNote), $email->getHtmlBody());
        $this->assertStringNotContainsString('<script>alert("xss")</script>', $email->getHtmlBody());
        $this->assertStringContainsString($actionUrl, $email->getTextBody());
        $this->assertStringContainsString($staffNote, $email->getTextBody());
        $this->assertStringNotContainsString('<table', $email->getTextBody());
    }
}
