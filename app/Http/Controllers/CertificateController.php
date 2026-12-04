<?php

namespace App\Http\Controllers;

use App\Http\Requests\StoreCertificateRequest;
use App\Models\Certificate;
use App\Models\Official;
use App\Models\Resident;
use App\Models\ServiceRequest;
use App\Support\CertificateFees;
use App\Support\PickupPassParser;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\View\View;

class CertificateController extends Controller
{
    /**
     * Display a listing of issued certificates.
     */
    public function index(Request $request): View
    {
        $filters = $request->validate([
            'search' => 'nullable|string|max:255',
            'type' => 'nullable|string|max:255',
        ]);

        $query = Certificate::with(['resident', 'releaser', 'serviceRequest.latestPayment']);

        if ($request->filled('search')) {
            $rawSearch = trim($filters['search']);
            $parsed = PickupPassParser::parse($rawSearch);

            if ($parsed['certificate_id'] !== null) {
                $query->whereKey($parsed['certificate_id']);
            } elseif ($parsed['request_id'] !== null) {
                $query->whereHas('serviceRequest', function (Builder $reqQuery) use ($parsed): void {
                    $reqQuery->whereKey($parsed['request_id']);
                });
            } else {
                $query->where(function (Builder $outer) use ($rawSearch, $parsed): void {
                    if ($parsed['numeric_id'] !== null) {
                        $outer->orWhereKey($parsed['numeric_id'])
                            ->orWhereHas('serviceRequest', fn (Builder $q) => $q->whereKey($parsed['numeric_id']));
                    }

                    $outer->orWhereHas('serviceRequest.payments', function (Builder $payQuery) use ($rawSearch): void {
                        $payQuery->where('receipt_number', 'like', "%{$rawSearch}%")
                            ->orWhere('provider_reference', 'like', "%{$rawSearch}%");
                    });

                    $outer->orWhere(function (Builder $textQuery) use ($rawSearch): void {
                        $terms = preg_split('/\s+/', $rawSearch) ?: [];
                        foreach ($terms as $term) {
                            $textQuery->where(function (Builder $certificateQuery) use ($term): void {
                                $certificateQuery->where('certificate_type', 'like', "%{$term}%")
                                    ->orWhere('purpose', 'like', "%{$term}%")
                                    ->orWhereHas('resident', function (Builder $residentQuery) use ($term): void {
                                        $residentQuery->where('first_name', 'like', "%{$term}%")
                                            ->orWhere('middle_name', 'like', "%{$term}%")
                                            ->orWhere('last_name', 'like', "%{$term}%");
                                    });
                            });
                        }
                    });
                });
            }
        }

        if (! empty($filters['type'])) {
            $query->where('certificate_type', $filters['type']);
        }

        $certificates = $query->latest('date_issued')->latest('id')->paginate(10)->withQueryString();
        $residents = Resident::orderBy('last_name')->get();
        $selectedResidentId = $request->query('resident_id');
        $certificateFees = CertificateFees::rates();

        return view('certificates.index', compact('certificates', 'residents', 'selectedResidentId', 'certificateFees'));
    }

    /**
     * Show the form for issuing a new certificate.
     */
    public function create(Request $request): View
    {
        // Pwedeng mag-pass ng resident_id galing sa profile view
        $selectedResidentId = $request->query('resident_id');

        $residents = Resident::orderBy('last_name')->get();
        $certificateFees = CertificateFees::rates();

        return view('certificates.create', compact('residents', 'selectedResidentId', 'certificateFees'));
    }

    /**
     * Store a newly issued certificate in storage.
     */
    public function store(StoreCertificateRequest $request): RedirectResponse
    {
        $validated = $request->validated();
        $validated['fee'] = CertificateFees::amountFor($validated['certificate_type']);

        $certificate = Certificate::create($validated);

        return redirect()->route('certificates.show', [$certificate])
            ->with('success', 'Certificate issued successfully! You may now print it.');
    }

    /**
     * Display the printable certificate document.
     */
    public function show(Certificate $certificate): View
    {
        $certificate->load(['resident.household', 'releaser', 'serviceRequest.latestPayment']);

        // Kukunin ang Punong Barangay / Captain para sa signature block
        $captain = Official::where('position', 'like', '%Captain%')
            ->orWhere('position', 'like', '%Punong Barangay%')
            ->first();

        return view('certificates.show', compact('certificate', 'captain'));
    }

    public function recordPrint(Certificate $certificate): JsonResponse
    {
        $updated = DB::transaction(function () use ($certificate): Certificate {
            $locked = Certificate::query()->lockForUpdate()->findOrFail($certificate->id);
            $locked->forceFill([
                'print_count' => $locked->print_count + 1,
                'last_printed_at' => now(),
            ])->save();

            return $locked;
        });

        return response()->json([
            'print_count' => $updated->print_count,
            'last_printed_at' => $updated->last_printed_at?->timezone('Asia/Manila')->format('M j, Y · g:i A'),
        ]);
    }

    public function release(Request $request, Certificate $certificate): RedirectResponse|JsonResponse
    {
        $validated = $request->validate([
            'claimed_by' => 'nullable|string|max:150',
        ]);

        [$releasedNow, $locked] = DB::transaction(function () use ($request, $certificate, $validated): array {
            $locked = Certificate::query()
                ->with(['resident', 'releaser', 'serviceRequest'])
                ->lockForUpdate()
                ->findOrFail($certificate->id);

            if ($locked->released_at !== null) {
                return [false, $locked];
            }

            $claimer = trim((string) ($validated['claimed_by'] ?? ''))
                ?: ($locked->resident?->full_name ?? 'Resident');

            $locked->update([
                'released_at' => now(),
                'released_by' => $request->user()->id,
                'claimed_by' => $claimer,
            ]);
            $locked->serviceRequest?->touch();
            $locked->load('releaser');

            return [true, $locked];
        });

        $releasedAtFormatted = $locked->released_at?->timezone('Asia/Manila')->format('M j, Y · g:i A');
        $releasedByName = $locked->releaser?->name ?? 'Barangay Staff';

        if ($request->expectsJson()) {
            return response()->json([
                'released' => $releasedNow,
                'already_released' => ! $releasedNow,
                'message' => $releasedNow
                    ? "Certificate #{$locked->controlNumber()} marked as released to {$locked->claimed_by}."
                    : "Already released on {$releasedAtFormatted} to {$locked->claimed_by} by {$releasedByName}.",
                'released_at' => $releasedAtFormatted,
                'released_by' => $releasedByName,
                'claimed_by' => $locked->claimed_by,
                'print_count' => $locked->print_count,
            ], $releasedNow ? 200 : 409);
        }

        return redirect()->route('certificates.show', $locked)
            ->with(
                $releasedNow ? 'success' : 'warning',
                $releasedNow
                    ? "Certificate #{$locked->controlNumber()} marked as released to {$locked->claimed_by}."
                    : "This certificate was already released on {$releasedAtFormatted} to {$locked->claimed_by}.",
            );
    }

    /**
     * Remove or void the certificate record.
     */
    public function destroy(Certificate $certificate): RedirectResponse
    {
        if (ServiceRequest::query()->where('certificate_id', $certificate->id)->exists()) {
            return redirect()->route('certificates.index')
                ->with('warning', 'This certificate is linked to a completed resident request and cannot be deleted here.');
        }

        $certificate->delete();

        return redirect()->route('certificates.index')
            ->with('success', 'Certificate record deleted successfully!');
    }
}
