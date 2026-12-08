<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\OnlinePayments;
use App\Http\Resources\IncidentReportResource;
use App\Http\Resources\ServiceRequestResource;
use App\Http\Resources\UserResource;
use App\Models\BarangayAdvisory;
use App\Models\Blotter;
use App\Models\Certificate;
use App\Models\Household;
use App\Models\IncidentAlertContact;
use App\Models\IncidentReport;
use App\Models\Official;
use App\Models\Resident;
use App\Models\ServiceRequest;
use App\Support\CertificateFees;
use App\Support\CivicSafetyMonitor;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class DashboardController extends Controller
{
    public function health(): JsonResponse
    {
        return response()->json([
            'status' => 'ok',
            'app' => 'Kay-Anlog Connect API',
            'barangay' => 'Barangay Kay-Anlog, Calamba City, Laguna',
            'server_time' => now('Asia/Manila')->toIso8601String(),
        ]);
    }

    public function appVersion(): JsonResponse
    {
        $configuredUrl = trim((string) config('mobile_app.download_url', ''));

        return response()->json([
            'app' => 'Kay-Anlog Connect',
            'latest_version' => (string) config('mobile_app.latest_version', '1.0.0'),
            'latest_build' => (int) config('mobile_app.latest_build', 1),
            'min_supported_version' => (string) config('mobile_app.min_supported_version', '1.0.0'),
            'download_url' => $configuredUrl !== '' ? $configuredUrl : route('download.android'),
            'release_notes' => (string) config('mobile_app.release_notes'),
        ]);
    }

    public function services(): JsonResponse
    {
        return response()->json([
            'services' => $this->catalogPayload(),
            'incident_categories' => $this->incidentCategoriesPayload(),
        ]);
    }

    public function civicSafety(CivicSafetyMonitor $monitor): JsonResponse
    {
        $civicSafety = $monitor->snapshot();
        $advisories = BarangayAdvisory::query()
            ->active()
            ->latest('published_at')
            ->latest('id')
            ->limit(5)
            ->get()
            ->map(static fn (BarangayAdvisory $advisory): array => $advisory->toApiArray())
            ->values();

        return response()->json([
            'civic_safety' => $civicSafety,
            'advisories' => $advisories,
        ]);
    }

    /**
     * Secret-protected 24/7 external cron endpoint (e.g. cron-job.org every 10 minutes)
     * that refreshes live weather, Taal Volcano, USGS seismic, and #WalangPasok feeds
     * and auto-dispatches resident push + email alerts even when nobody has the app open.
     */
    public function syncCivicSafety(Request $request, CivicSafetyMonitor $monitor): JsonResponse
    {
        $expectedSecret = trim((string) config('civic_safety.sync_secret', ''));
        if ($expectedSecret === '') {
            return response()->json([
                'status' => 'unconfigured',
                'message' => 'Set CIVIC_SAFETY_SYNC_SECRET in the environment to enable automated cron sync.',
            ], 503);
        }

        $providedSecret = trim((string) (
            $request->header('X-Sync-Secret')
            ?: $request->bearerToken()
            ?: $request->query('secret', '')
        ));

        if ($providedSecret === '' || ! hash_equals($expectedSecret, $providedSecret)) {
            return response()->json([
                'status' => 'forbidden',
                'message' => 'Invalid sync secret.',
            ], 403);
        }

        $snapshot = $monitor->snapshot(forceRefresh: true);
        $activeCount = BarangayAdvisory::query()->active()->count();

        return response()->json([
            'status' => 'ok',
            'overall_level' => (string) ($snapshot['overall_level'] ?? 'ok'),
            'overall_label' => (string) ($snapshot['overall_label'] ?? 'Normal Civic Conditions'),
            'auto_published_count' => (int) ($snapshot['auto_published_count'] ?? 0),
            'active_advisories' => $activeCount,
            'synced_at' => (string) ($snapshot['updated_at'] ?? now('Asia/Manila')->toIso8601String()),
        ]);
    }

    public function index(Request $request, OnlinePayments $payments, CivicSafetyMonitor $civicSafetyMonitor): JsonResponse
    {
        $user = $request->user();
        $user->load([
            'resident.household' => static fn ($query) => $query->withCount('residents'),
        ]);

        $residentId = $user->resident_id;

        $requestQuery = ServiceRequest::query()->where('resident_id', $residentId);
        $statusTotals = (clone $requestQuery)
            ->select('status')
            ->selectRaw('COUNT(*) as total')
            ->groupBy('status')
            ->pluck('total', 'status');

        $requestCounts = [
            'total' => (int) $statusTotals->sum(),
            'pending' => (int) ($statusTotals[ServiceRequest::STATUS_PENDING] ?? 0),
            'awaiting_payment' => (int) ($statusTotals[ServiceRequest::STATUS_AWAITING_PAYMENT] ?? 0),
            'completed' => (int) ($statusTotals[ServiceRequest::STATUS_COMPLETED] ?? 0),
            'declined' => (int) ($statusTotals[ServiceRequest::STATUS_DECLINED] ?? 0),
        ];

        $activeRequest = (clone $requestQuery)
            ->with(['latestPayment', 'certificate', 'blotter.updates'])
            ->whereIn('status', [
                ServiceRequest::STATUS_AWAITING_PAYMENT,
                ServiceRequest::STATUS_PENDING,
            ])
            ->latest('updated_at')
            ->latest('id')
            ->first()
            ?? (clone $requestQuery)
                ->with(['latestPayment', 'certificate', 'blotter.updates'])
                ->where('type', ServiceRequest::TYPE_CERTIFICATE)
                ->where('status', ServiceRequest::STATUS_COMPLETED)
                ->whereHas('certificate', static fn ($q) => $q->whereNull('released_at'))
                ->latest('updated_at')
                ->latest('id')
                ->first()
            ?? (clone $requestQuery)
                ->with(['latestPayment', 'certificate', 'blotter.updates'])
                ->where('type', ServiceRequest::TYPE_BLOTTER)
                ->where('status', ServiceRequest::STATUS_COMPLETED)
                ->whereHas('blotter', static fn ($q) => $q->whereIn('status', Blotter::ACTIVE_STATUSES))
                ->latest('updated_at')
                ->latest('id')
                ->first();

        $recentRequests = (clone $requestQuery)
            ->with(['latestPayment', 'certificate', 'blotter.updates'])
            ->latest('updated_at')
            ->latest('id')
            ->limit(5)
            ->get();

        $incidentStatusTotals = IncidentReport::query()
            ->where('resident_id', $residentId)
            ->select('status')
            ->selectRaw('COUNT(*) as total')
            ->groupBy('status')
            ->pluck('total', 'status');

        $incidentCounts = [
            'total' => (int) $incidentStatusTotals->sum(),
            'active' => (int) collect(IncidentReport::ACTIVE_STATUSES)
                ->sum(static fn (string $status): int => (int) ($incidentStatusTotals[$status] ?? 0)),
        ];

        $recentIncidents = IncidentReport::query()
            ->where('resident_id', $residentId)
            ->with('updates')
            ->latest('updated_at')
            ->latest('id')
            ->limit(4)
            ->get();

        $tanodContact = IncidentAlertContact::query()
            ->where('team', 'tanod')
            ->where('is_active', true)
            ->first();

        $officials = Official::query()
            ->orderByRaw("CASE
                WHEN position LIKE '%Captain%' OR position LIKE '%Punong%' THEN 1
                WHEN position LIKE '%Kagawad%' THEN 2
                WHEN position LIKE '%SK%' THEN 3
                WHEN position LIKE '%Secretary%' THEN 4
                WHEN position LIKE '%Treasurer%' THEN 5
                ELSE 6
            END")
            ->orderBy('name')
            ->limit(6)
            ->get()
            ->map(static fn (Official $official): array => [
                'id' => $official->id,
                'name' => $official->name,
                'position' => $official->position,
            ])
            ->values();

        $civicSafety = $civicSafetyMonitor->snapshot();
        $activeAdvisories = BarangayAdvisory::query()
            ->active()
            ->latest('published_at')
            ->latest('id')
            ->limit(5)
            ->get()
            ->map(static fn (BarangayAdvisory $advisory): array => $advisory->toApiArray())
            ->values();

        return response()->json([
            'user' => new UserResource($user),
            'request_counts' => $requestCounts,
            'incident_counts' => $incidentCounts,
            'active_request' => $activeRequest !== null ? new ServiceRequestResource($activeRequest) : null,
            'recent_requests' => ServiceRequestResource::collection($recentRequests),
            'recent_incidents' => IncidentReportResource::collection($recentIncidents),
            'services' => $this->catalogPayload(),
            'incident_categories' => $this->incidentCategoriesPayload(),
            'tanod_hotline' => [
                'contact_name' => $tanodContact?->contact_name ?? 'Barangay Kay-Anlog Tanod Desk',
                'phone' => $tanodContact?->phone ?: '(049) 545-8120',
            ],
            'barangay_stats' => [
                'residents' => Resident::count(),
                'households' => Household::count(),
                'certificates_issued' => Certificate::count(),
            ],
            'officials' => $officials,
            'payment_providers' => $payments->availableProviders(),
            'civic_safety' => $civicSafety,
            'advisories' => $activeAdvisories,
        ]);
    }

    /**
     * Build the enriched official barangay certificate catalog backed by CertificateFees.
     *
     * @return list<array<string, mixed>>
     */
    private function catalogPayload(): array
    {
        $metadata = [
            'Barangay Clearance' => [
                'category' => 'Clearance',
                'badge' => 'Most Requested',
                'subtitle' => 'Official Civic Good-Standing Certificate',
                'summary' => 'Required for local employment, postal ID, NBI, and general government transactions.',
                'turnaround' => 'Same-Day',
                'validity' => '6 Months',
                'requirements' => [
                    'Verified Barangay Kay-Anlog resident profile (auto-checked)',
                    'Any valid government-issued ID upon barangay hall pickup',
                    'Clear purpose of request (Employment, Bank, Postal ID, etc.)',
                ],
                'steps' => [
                    'Fill in your purpose and submit your request online in under 1 minute.',
                    'Barangay Secretary reviews your resident record and approves release.',
                    'Settle the fee (Maya / QRPh, PayPal, or Cash at Window 2) and claim with your QR pass.',
                ],
            ],
            'Certificate of Residency' => [
                'category' => 'Residency',
                'badge' => 'Standard',
                'subtitle' => 'Proof of Official Barangay Residency',
                'summary' => 'Confirms verified residence in Barangay Kay-Anlog for banks, utilities, and schools.',
                'turnaround' => 'Same-Day',
                'validity' => '6 Months',
                'requirements' => [
                    'Verified Barangay Kay-Anlog resident record with active household',
                    'Valid government or school ID upon claiming',
                    'Specific requesting institution or purpose',
                ],
                'steps' => [
                    'Select Certificate of Residency and specify your purpose.',
                    'Barangay staff verifies your household address and length of stay.',
                    'Complete payment and present your Digital QR Pass at Window 2.',
                ],
            ],
            'Certificate of Indigency' => [
                'category' => 'Indigency',
                'badge' => 'No Fee',
                'subtitle' => 'Social, Medical & Scholarship Assistance',
                'summary' => 'Issued free of charge for medical assistance, DSWD aid, and educational scholarships.',
                'turnaround' => 'Priority Release',
                'validity' => '3 Months',
                'requirements' => [
                    'Verified Barangay Kay-Anlog resident profile',
                    'Purpose details (Medical, DSWD, Educational Scholarship, etc.)',
                    'Valid ID of resident or immediate family claimant',
                ],
                'steps' => [
                    'Submit your Certificate of Indigency request with supporting purpose.',
                    'Barangay staff validates and issues the certificate at no cost.',
                    'Present your Digital QR Pass at Window 2 for priority pickup.',
                ],
            ],
            'Business Clearance' => [
                'category' => 'Business',
                'badge' => 'Business',
                'subtitle' => 'Annual Operating Permit Clearance',
                'summary' => 'Required clearance for sari-sari stores, home enterprises, and local barangay businesses.',
                'turnaround' => '1–2 Days',
                'validity' => '1 Year',
                'requirements' => [
                    'Verified Barangay Kay-Anlog resident/proprietor record',
                    'Business name, location/purok, and nature of business',
                    'DTI / SEC registration (for renewal or registered enterprises)',
                ],
                'steps' => [
                    'Submit your business clearance request with business details in purpose.',
                    'Barangay Secretary reviews compliance and unlocks fee settlement.',
                    'Settle ₱100.00 fee online or at Treasury and claim your clearance.',
                ],
            ],
        ];

        $catalog = [];
        foreach (CertificateFees::rates() as $type => $amount) {
            $meta = $metadata[$type] ?? [
                'category' => 'Clearance',
                'badge' => 'Official',
                'subtitle' => 'Barangay Kay-Anlog Official Document',
                'summary' => 'Official barangay certification issued by Barangay Kay-Anlog.',
                'turnaround' => 'Same-Day',
                'validity' => '6 Months',
                'requirements' => ['Verified resident profile', 'Valid ID upon pickup'],
                'steps' => ['Submit request', 'Staff verification', 'Claim at Barangay Hall'],
            ];

            $catalog[] = [
                'type' => $type,
                'fee_amount' => (float) $amount,
                'fee_label' => CertificateFees::labelFor($type),
                ...$meta,
            ];
        }

        return $catalog;
    }

    /**
     * @return list<array{key: string, label: string, team: string, team_label: string}>
     */
    private function incidentCategoriesPayload(): array
    {
        $items = [];
        foreach (IncidentReport::CATEGORY_TEAMS as $key => [$label, $team]) {
            $items[] = [
                'key' => $key,
                'label' => $label,
                'team' => $team,
                'team_label' => IncidentReport::TEAM_LABELS[$team] ?? IncidentReport::TEAM_LABELS['admin'],
            ];
        }

        return $items;
    }
}
