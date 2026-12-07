<?php

namespace App\Support;

use App\Models\Blotter;
use App\Models\Certificate;
use App\Models\Resident;
use App\Models\ServiceRequest;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Support\Collection;

class ServiceRequestEligibilityChecker
{
    /**
     * Evaluate real-time resident eligibility, derogatory blotter records,
     * duplicate requests, and document-specific policies for staff review.
     *
     * @return array{
     *     overall_status: 'clear'|'warning'|'danger',
     *     overall_label: string,
     *     flagged_count: int,
     *     checks: list<array{
     *         key: string,
     *         title: string,
     *         status: 'clear'|'info'|'warning'|'danger',
     *         badge: string,
     *         detail: string,
     *         links: list<array{label: string, url: string}>
     *     }>
     * }
     */
    public function evaluate(ServiceRequest $serviceRequest): array
    {
        $resident = $serviceRequest->resident;

        $checks = [
            $this->checkResidentProfile($resident),
            $this->checkBlotterRecords($serviceRequest, $resident),
            $this->checkDuplicateAndRecentActivity($serviceRequest, $resident),
            $this->checkDocumentPolicy($serviceRequest, $resident),
        ];

        $dangerCount = count(array_filter($checks, fn (array $check): bool => $check['status'] === 'danger'));
        $warningCount = count(array_filter($checks, fn (array $check): bool => $check['status'] === 'warning'));
        $flaggedCount = $dangerCount + $warningCount;

        if ($dangerCount > 0) {
            $overallStatus = 'danger';
            $overallLabel = $dangerCount === 1
                ? 'Hold — 1 flagged record'
                : "Hold — {$dangerCount} flagged records";
        } elseif ($warningCount > 0) {
            $overallStatus = 'warning';
            $overallLabel = $warningCount === 1
                ? '1 item needs attention'
                : "{$warningCount} items need attention";
        } else {
            $overallStatus = 'clear';
            $overallLabel = 'All automated checks clear';
        }

        return [
            'overall_status' => $overallStatus,
            'overall_label' => $overallLabel,
            'flagged_count' => $flaggedCount,
            'checks' => $checks,
        ];
    }

    /**
     * @return array{
     *     key: string,
     *     title: string,
     *     status: 'clear'|'info'|'warning'|'danger',
     *     badge: string,
     *     detail: string,
     *     links: list<array{label: string, url: string}>
     * }
     */
    private function checkResidentProfile(?Resident $resident): array
    {
        if ($resident === null) {
            return [
                'key' => 'resident_profile',
                'title' => 'Resident & census record',
                'status' => 'danger',
                'badge' => 'Record missing',
                'detail' => 'No linked resident profile was found for this submission. Verify the resident record before proceeding.',
                'links' => [],
            ];
        }

        $links = [[
            'label' => 'Open resident profile',
            'url' => route('residents.show', $resident),
        ]];

        if (! filled($resident->address)) {
            return [
                'key' => 'resident_profile',
                'title' => 'Resident & census record',
                'status' => 'warning',
                'badge' => 'Incomplete address',
                'detail' => 'Resident record has no Barangay Kay-Anlog address on file. Confirm current residency before approving.',
                'links' => $links,
            ];
        }

        $facts = [
            $resident->user !== null ? 'Verified resident account' : 'Walk-in / unlinked account',
            $resident->household !== null
                ? 'Household '.$resident->household->household_number
                : 'No household linked',
            $resident->is_voter ? 'Registered voter' : 'Non-voter',
        ];

        return [
            'key' => 'resident_profile',
            'title' => 'Resident & census record',
            'status' => 'clear',
            'badge' => 'Verified profile',
            'detail' => implode(' · ', $facts).'.',
            'links' => $links,
        ];
    }

    /**
     * @return array{
     *     key: string,
     *     title: string,
     *     status: 'clear'|'info'|'warning'|'danger',
     *     badge: string,
     *     detail: string,
     *     links: list<array{label: string, url: string}>
     * }
     */
    private function checkBlotterRecords(ServiceRequest $serviceRequest, ?Resident $resident): array
    {
        if ($resident === null) {
            return [
                'key' => 'blotter_records',
                'title' => 'Derogatory / blotter check',
                'status' => 'warning',
                'badge' => 'Unable to verify',
                'detail' => 'Cannot cross-check blotter records because the resident profile is unavailable.',
                'links' => [],
            ];
        }

        $excludeBlotterId = $serviceRequest->blotter_id;

        /** @var Collection<int, Blotter> $respondentBlotters */
        $respondentBlotters = Blotter::query()
            ->when($excludeBlotterId !== null, fn (Builder $q) => $q->whereKeyNot($excludeBlotterId))
            ->where(fn (Builder $q) => $this->applyResidentNameMatch($q, 'respondent', $resident))
            ->latest('incident_date')
            ->latest('id')
            ->limit(10)
            ->get();

        $activeRespondent = $respondentBlotters
            ->filter(fn (Blotter $b): bool => in_array($b->status, Blotter::ACTIVE_STATUSES, true))
            ->values();

        if ($activeRespondent->isNotEmpty()) {
            $count = $activeRespondent->count();
            $isClearance = $serviceRequest->type === ServiceRequest::TYPE_CERTIFICATE
                && $serviceRequest->certificate_type === 'Barangay Clearance';

            $summaryList = $activeRespondent
                ->take(2)
                ->map(fn (Blotter $b): string => 'Case #'.$b->id.' ('.$b->statusLabel().')')
                ->implode(', ');

            return [
                'key' => 'blotter_records',
                'title' => 'Derogatory / blotter check',
                'status' => $isClearance ? 'danger' : 'warning',
                'badge' => $isClearance ? 'Derogatory record found' : 'Active respondent case',
                'detail' => $isClearance
                    ? "{$count} active blotter ".($count === 1 ? 'case lists' : 'cases list')." this resident as respondent: {$summaryList}. Verify Lupong Tagapamayapa clearance before approving a Barangay Clearance."
                    : "{$count} active blotter ".($count === 1 ? 'case lists' : 'cases list')." this resident as respondent: {$summaryList}. Review case standing before deciding.",
                'links' => $activeRespondent
                    ->take(3)
                    ->map(fn (Blotter $b): array => [
                        'label' => 'Case #'.$b->id.' · '.$b->statusLabel(),
                        'url' => route('blotters.show', $b),
                    ])
                    ->all(),
            ];
        }

        /** @var Collection<int, Blotter> $activeComplainant */
        $activeComplainant = Blotter::query()
            ->when($excludeBlotterId !== null, fn (Builder $q) => $q->whereKeyNot($excludeBlotterId))
            ->whereIn('status', Blotter::ACTIVE_STATUSES)
            ->where(fn (Builder $q) => $this->applyResidentNameMatch($q, 'complainant', $resident))
            ->latest('incident_date')
            ->latest('id')
            ->limit(5)
            ->get();

        if ($activeComplainant->isNotEmpty()) {
            $count = $activeComplainant->count();

            return [
                'key' => 'blotter_records',
                'title' => 'Derogatory / blotter check',
                'status' => 'info',
                'badge' => 'Complainant only',
                'detail' => "No derogatory cases as respondent. Resident has {$count} active blotter ".($count === 1 ? 'case' : 'cases').' filed as complainant.',
                'links' => $activeComplainant
                    ->take(2)
                    ->map(fn (Blotter $b): array => [
                        'label' => 'Case #'.$b->id.' · '.$b->statusLabel(),
                        'url' => route('blotters.show', $b),
                    ])
                    ->all(),
            ];
        }

        if ($respondentBlotters->isNotEmpty()) {
            $count = $respondentBlotters->count();

            return [
                'key' => 'blotter_records',
                'title' => 'Derogatory / blotter check',
                'status' => 'info',
                'badge' => 'Past case closed',
                'detail' => "No active blotter cases. {$count} prior respondent ".($count === 1 ? 'case is' : 'cases are').' already settled or dismissed.',
                'links' => $respondentBlotters
                    ->take(2)
                    ->map(fn (Blotter $b): array => [
                        'label' => 'Case #'.$b->id.' · '.$b->statusLabel(),
                        'url' => route('blotters.show', $b),
                    ])
                    ->all(),
            ];
        }

        return [
            'key' => 'blotter_records',
            'title' => 'Derogatory / blotter check',
            'status' => 'clear',
            'badge' => 'No active cases',
            'detail' => 'No active or pending blotter cases found under this resident\'s name.',
            'links' => [],
        ];
    }

    /**
     * @return array{
     *     key: string,
     *     title: string,
     *     status: 'clear'|'info'|'warning'|'danger',
     *     badge: string,
     *     detail: string,
     *     links: list<array{label: string, url: string}>
     * }
     */
    private function checkDuplicateAndRecentActivity(ServiceRequest $serviceRequest, ?Resident $resident): array
    {
        if ($resident === null) {
            return [
                'key' => 'duplicate_requests',
                'title' => 'Duplicate & recent activity',
                'status' => 'info',
                'badge' => 'Not available',
                'detail' => 'Cannot check prior request history without a linked resident profile.',
                'links' => [],
            ];
        }

        if ($serviceRequest->type === ServiceRequest::TYPE_BLOTTER) {
            $otherOpenBlotters = ServiceRequest::query()
                ->where('resident_id', $resident->id)
                ->where('type', ServiceRequest::TYPE_BLOTTER)
                ->where('status', ServiceRequest::STATUS_PENDING)
                ->whereKeyNot($serviceRequest->id)
                ->latest('id')
                ->limit(3)
                ->get();

            if ($otherOpenBlotters->isNotEmpty()) {
                $count = $otherOpenBlotters->count();

                return [
                    'key' => 'duplicate_requests',
                    'title' => 'Duplicate & recent activity',
                    'status' => 'warning',
                    'badge' => 'Other open report',
                    'detail' => "Resident has {$count} other pending blotter ".($count === 1 ? 'submission' : 'submissions').'. Confirm whether this describes a separate incident.',
                    'links' => $otherOpenBlotters
                        ->map(fn (ServiceRequest $other): array => [
                            'label' => $other->referenceCode(),
                            'url' => route('service-requests.show', $other),
                        ])
                        ->all(),
                ];
            }

            return [
                'key' => 'duplicate_requests',
                'title' => 'Duplicate & recent activity',
                'status' => 'clear',
                'badge' => 'No duplicates',
                'detail' => 'No other pending blotter submissions from this resident.',
                'links' => [],
            ];
        }

        $docType = (string) $serviceRequest->certificate_type;

        $openDuplicates = ServiceRequest::query()
            ->where('resident_id', $resident->id)
            ->where('type', ServiceRequest::TYPE_CERTIFICATE)
            ->where('certificate_type', $docType)
            ->whereIn('status', [ServiceRequest::STATUS_PENDING, ServiceRequest::STATUS_AWAITING_PAYMENT])
            ->whereKeyNot($serviceRequest->id)
            ->latest('id')
            ->limit(3)
            ->get();

        if ($openDuplicates->isNotEmpty()) {
            $count = $openDuplicates->count();

            return [
                'key' => 'duplicate_requests',
                'title' => 'Duplicate & recent activity',
                'status' => 'warning',
                'badge' => 'Duplicate open request',
                'detail' => "Resident already has {$count} other open {$docType} ".($count === 1 ? 'request' : 'requests').'. Confirm this is not an accidental duplicate before approving.',
                'links' => $openDuplicates
                    ->map(fn (ServiceRequest $other): array => [
                        'label' => $other->referenceCode().' · '.$other->status,
                        'url' => route('service-requests.show', $other),
                    ])
                    ->all(),
            ];
        }

        $recentCertificates = Certificate::query()
            ->where('resident_id', $resident->id)
            ->where('certificate_type', $docType)
            ->when($serviceRequest->certificate_id !== null, fn (Builder $q) => $q->whereKeyNot($serviceRequest->certificate_id))
            ->where('date_issued', '>=', today('Asia/Manila')->subDays(30)->toDateString())
            ->latest('date_issued')
            ->latest('id')
            ->limit(3)
            ->get();

        if ($recentCertificates->isNotEmpty()) {
            $latest = $recentCertificates->first();
            $count = $recentCertificates->count();
            $issuedDate = $latest->date_issued?->format('M j, Y') ?? 'recently';

            return [
                'key' => 'duplicate_requests',
                'title' => 'Duplicate & recent activity',
                'status' => 'info',
                'badge' => 'Issued recently',
                'detail' => "{$count} {$docType} ".($count === 1 ? 'was' : 'were')." already issued in the last 30 days (latest: {$latest->controlNumber()} on {$issuedDate}). Confirm if a new copy or purpose is required.",
                'links' => $recentCertificates
                    ->take(2)
                    ->map(fn (Certificate $cert): array => [
                        'label' => $cert->controlNumber().' · '.($cert->date_issued?->format('M j') ?? 'Issued'),
                        'url' => route('certificates.show', $cert),
                    ])
                    ->all(),
            ];
        }

        return [
            'key' => 'duplicate_requests',
            'title' => 'Duplicate & recent activity',
            'status' => 'clear',
            'badge' => 'No duplicates',
            'detail' => "No other open requests or recent issuances of {$docType} within the last 30 days.",
            'links' => [],
        ];
    }

    /**
     * @return array{
     *     key: string,
     *     title: string,
     *     status: 'clear'|'info'|'warning'|'danger',
     *     badge: string,
     *     detail: string,
     *     links: list<array{label: string, url: string}>
     * }
     */
    private function checkDocumentPolicy(ServiceRequest $serviceRequest, ?Resident $resident): array
    {
        if ($serviceRequest->type === ServiceRequest::TYPE_BLOTTER) {
            $respondent = trim((string) $serviceRequest->respondent);
            if ($respondent === '' || strcasecmp($respondent, 'Unknown') === 0) {
                return [
                    'key' => 'document_policy',
                    'title' => 'Intake & policy check',
                    'status' => 'warning',
                    'badge' => 'Unknown respondent',
                    'detail' => 'Respondent is listed as Unknown. Clarify party details with the complainant before scheduling Lupon mediation.',
                    'links' => [],
                ];
            }

            return [
                'key' => 'document_policy',
                'title' => 'Intake & policy check',
                'status' => 'info',
                'badge' => 'Lupon intake review',
                'detail' => 'Verify the incident narrative and respondent details before logging an official Lupong Tagapamayapa case.',
                'links' => [],
            ];
        }

        $docType = (string) $serviceRequest->certificate_type;
        $purpose = trim((string) $serviceRequest->purpose);

        if ($docType === 'Certificate of Indigency') {
            $recentIndigencyCount = $resident !== null
                ? Certificate::query()
                    ->where('resident_id', $resident->id)
                    ->where('certificate_type', 'Certificate of Indigency')
                    ->when($serviceRequest->certificate_id !== null, fn (Builder $q) => $q->whereKeyNot($serviceRequest->certificate_id))
                    ->where('date_issued', '>=', today('Asia/Manila')->subDays(90)->toDateString())
                    ->count()
                : 0;

            if ($recentIndigencyCount >= 2) {
                return [
                    'key' => 'document_policy',
                    'title' => 'Document policy & fee check',
                    'status' => 'warning',
                    'badge' => 'Frequent free requests',
                    'detail' => "Fee-exempt (₱0.00) and issues immediately upon approval. Resident already received {$recentIndigencyCount} Certificates of Indigency in the last 90 days — verify indigency eligibility and purpose.",
                    'links' => [],
                ];
            }

            return [
                'key' => 'document_policy',
                'title' => 'Document policy & fee check',
                'status' => 'info',
                'badge' => 'Fee-exempt verification',
                'detail' => 'Certificate of Indigency is free (₱0.00) and issues immediately upon approval. Confirm financial-assistance eligibility and stated purpose.',
                'links' => [],
            ];
        }

        if (mb_strlen($purpose) < 6) {
            return [
                'key' => 'document_policy',
                'title' => 'Document policy & fee check',
                'status' => 'warning',
                'badge' => 'Brief purpose',
                'detail' => 'The stated purpose is very short. Verify it is specific enough to print on an official barangay document before approving.',
                'links' => [],
            ];
        }

        if ($docType === 'Business Clearance') {
            return [
                'key' => 'document_policy',
                'title' => 'Document policy & fee check',
                'status' => 'info',
                'badge' => 'Business verification',
                'detail' => 'Confirm business activity, Kay-Anlog site compliance, and purpose before unlocking the ₱100.00 fee.',
                'links' => [],
            ];
        }

        if ($docType === 'Certificate of Residency') {
            return [
                'key' => 'document_policy',
                'title' => 'Document policy & fee check',
                'status' => 'info',
                'badge' => 'Residency confirmation',
                'detail' => 'Confirm the resident currently resides at the address on file before unlocking the ₱50.00 fee.',
                'links' => [],
            ];
        }

        $feeAmount = (float) ($serviceRequest->fee_amount ?? 0);
        $feeLabel = $feeAmount > 0 ? '₱'.number_format($feeAmount, 2) : 'Free';

        return [
            'key' => 'document_policy',
            'title' => 'Document policy & fee check',
            'status' => 'clear',
            'badge' => 'Payment-protected',
            'detail' => "Purpose is stated clearly. Payment ({$feeLabel}) unlocks only after staff approval so residents never pay before eligibility is verified.",
            'links' => [],
        ];
    }

    private function applyResidentNameMatch(Builder $query, string $column, Resident $resident): void
    {
        $first = $this->sanitizeLikeTerm($resident->first_name);
        $last = $this->sanitizeLikeTerm($resident->last_name);
        $full = $this->sanitizeLikeTerm($resident->full_name);

        if ($first !== '' && $last !== '') {
            $query->where(function (Builder $nameQuery) use ($column, $first, $last): void {
                $nameQuery
                    ->whereRaw("LOWER({$column}) LIKE ?", ['%'.$first.'%'])
                    ->whereRaw("LOWER({$column}) LIKE ?", ['%'.$last.'%']);
            });

            return;
        }

        if ($full !== '') {
            $query->whereRaw("LOWER({$column}) LIKE ?", ['%'.$full.'%']);

            return;
        }

        $query->whereRaw('1 = 0');
    }

    private function sanitizeLikeTerm(?string $value): string
    {
        $cleaned = trim((string) $value);
        $cleaned = str_replace(['%', '_'], '', $cleaned);

        return mb_strtolower($cleaned);
    }
}
