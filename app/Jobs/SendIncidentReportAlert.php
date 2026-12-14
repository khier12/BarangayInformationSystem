<?php

namespace App\Jobs;

use App\Http\PhilSms;
use App\Mail\IncidentReportAlert;
use App\Models\IncidentReport;
use App\Support\IncidentAlertRecipients;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Str;
use Throwable;

class SendIncidentReportAlert implements ShouldQueue
{
    use Queueable;

    public int $tries = 1;

    public function __construct(public int $incidentReportId) {}

    public function handle(PhilSms $sms, IncidentAlertRecipients $alertRecipients): void
    {
        $report = IncidentReport::query()->find($this->incidentReportId);

        if ($report === null) {
            return;
        }

        $report->loadMissing('resident');
        $recipients = $alertRecipients->forTeam($report->suggested_team);
        $phone = $sms->normalizePhoneNumber($recipients['phone'] ?? null);
        $email = $recipients['email'] ?? null;
        $identityDetails = array_values(array_filter([
            $report->resident?->full_name,
            $report->resident?->contact_number,
        ], fn (?string $detail): bool => filled($detail)));

        $location = $this->redactIdentity($report->location, $identityDetails);
        $description = $this->redactIdentity($report->description, $identityDetails);
        $teamLabel = $report->assignedTeamLabel() ?? $report->suggestedTeamLabel();
        [$defaultUrgency, $defaultReason] = $this->defaultUrgencyForCategory($report->category);

        /** @var array<string, mixed> $ai */
        $ai = is_array($report->ai_analysis) ? $report->ai_analysis : [];
        $urgencyLevel = filled($ai['urgency_level'] ?? null)
            ? strtolower(trim((string) $ai['urgency_level']))
            : $defaultUrgency;
        $urgencyReason = $this->redactIdentity(
            filled($ai['urgency_reason'] ?? null) ? (string) $ai['urgency_reason'] : $defaultReason,
            $identityDetails,
        );
        $sceneSummary = filled($ai['scene_summary'] ?? null)
            ? $this->redactIdentity((string) $ai['scene_summary'], $identityDetails)
            : null;
        $suggestedFirstAction = filled($ai['suggested_first_action'] ?? null)
            ? $this->redactIdentity((string) $ai['suggested_first_action'], $identityDetails)
            : null;
        $photoMatchesReport = array_key_exists('photo_matches_report', $ai)
            ? (bool) $ai['photo_matches_report']
            : null;
        $matchNote = filled($ai['match_note'] ?? null)
            ? $this->redactIdentity((string) $ai['match_note'], $identityDetails)
            : null;
        $evidenceNote = $this->resolveEvidenceNote($report, $photoMatchesReport);

        $occurredAt = $report->occurred_at->timezone('Asia/Manila')->format('M j, Y g:i A');
        $urgencyTag = strtoupper($urgencyLevel);
        $header = implode("\n", [
            "[{$urgencyTag}] NEW BARANGAY REPORT",
            "Ref: {$report->reference_number}",
            "Team: {$teamLabel}",
            "Category: {$report->categoryLabel()}",
            "When: {$occurredAt}",
        ]);
        $sections = [
            $header,
            'Where: '.Str::limit(Str::squish($location), 80),
            'Details: '.Str::limit(Str::squish($description), 120),
        ];

        if ($suggestedFirstAction !== null) {
            $sections[] = 'Action: '.Str::limit(Str::squish($suggestedFirstAction), 120);
        }

        if ($report->keep_identity_confidential) {
            $sections[] = 'Confidential: Keep reporter identity private.';
        }

        $message = implode("\n\n", $sections);
        $smsStatus = filled($recipients['phone'] ?? null) ? 'failed' : 'not_configured';
        $emailStatus = filled($email) ? 'failed' : 'not_configured';

        if ($phone !== null && $sms->isConfigured()) {
            $smsStatus = $sms->send($phone, $message);
        }

        if (filled($email)) {
            try {
                Mail::to($email)->send(new IncidentReportAlert(
                    referenceNumber: $report->reference_number,
                    categoryLabel: $report->categoryLabel(),
                    location: $location,
                    occurredAt: $occurredAt,
                    description: $description,
                    identityConfidential: $report->keep_identity_confidential,
                    teamLabel: $teamLabel,
                    urgencyLevel: $urgencyLevel,
                    urgencyReason: $urgencyReason,
                    sceneSummary: $sceneSummary,
                    suggestedFirstAction: $suggestedFirstAction,
                    photoMatchesReport: $photoMatchesReport,
                    matchNote: $matchNote,
                    evidenceNote: $evidenceNote,
                ));
                $emailStatus = 'submitted';
            } catch (Throwable $exception) {
                $emailStatus = 'failed';

                Log::warning('Incident report email alert failed.', [
                    'incident_report_id' => $report->id,
                    'reference_number' => $report->reference_number,
                    'team' => $report->suggested_team,
                    'reason' => $this->emailFailureReason($exception),
                    'exception' => $exception::class,
                ]);
            }
        }

        $report->forceFill([
            'alert_sms_status' => $smsStatus,
            'alert_email_status' => $emailStatus,
        ])->save();
    }

    /**
     * @param  list<string>  $identityDetails
     */
    private function redactIdentity(string $text, array $identityDetails): string
    {
        foreach ($identityDetails as $identityDetail) {
            $text = str_ireplace($identityDetail, '[resident]', $text);
        }

        return $text;
    }

    /**
     * @return array{0: string, 1: string}
     */
    private function defaultUrgencyForCategory(string $category): array
    {
        return match ($category) {
            'domestic_disturbance', 'suspicious_activity', 'public_disturbance' => [
                'high',
                'Priority field response recommended based on incident category.',
            ],
            'other' => [
                'low',
                'Routine barangay concern for team follow-up.',
            ],
            default => [
                'moderate',
                'Standard barangay duty team response required.',
            ],
        };
    }

    private function resolveEvidenceNote(IncidentReport $report, ?bool $photoMatchesReport): string
    {
        if (blank($report->evidence_path)) {
            return 'No media attached';
        }

        $isImage = str_starts_with(strtolower((string) $report->evidence_mime), 'image/');

        if ($isImage && $photoMatchesReport === true) {
            return 'Photo attached (AI verified — matches report)';
        }

        if ($isImage && $photoMatchesReport === false) {
            return 'Photo attached (AI flagged mismatch — verify on site)';
        }

        return $isImage
            ? 'Photo attached (on file with barangay admin)'
            : 'Video/media attached (on file with barangay admin)';
    }

    private function emailFailureReason(Throwable $exception): string
    {
        $message = Str::lower($exception->getMessage());

        return match (true) {
            Str::contains($message, ['535', 'authenticat', 'credential']) => 'authentication_failed',
            Str::contains($message, ['certificate', 'tls', 'crypto']) => 'tls_failed',
            Str::contains($message, ['timed out', 'connection', 'getaddrinfo', 'php_network_getaddresses']) => 'connection_failed',
            default => 'mail_transport_error',
        };
    }
}
