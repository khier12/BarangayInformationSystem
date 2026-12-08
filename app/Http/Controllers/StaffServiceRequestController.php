<?php

namespace App\Http\Controllers;

use App\Http\Requests\ReviewServiceRequest;
use App\Jobs\SendResidentPushNotification;
use App\Jobs\SendServiceRequestReviewNotification;
use App\Models\Blotter;
use App\Models\Certificate;
use App\Models\Payment;
use App\Models\ServiceRequest;
use App\Support\CertificateFees;
use App\Support\LiveSignatures;
use App\Support\PickupPassParser;
use App\Support\ServiceRequestEligibilityChecker;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;
use Illuminate\View\View;

class StaffServiceRequestController extends Controller
{
    public function index(Request $request): View
    {
        $filters = $request->validate([
            'status' => 'nullable|in:Pending,Awaiting Payment,Completed,Declined',
            'search' => 'nullable|string|max:255',
        ]);
        $status = $filters['status'] ?? ServiceRequest::STATUS_PENDING;
        $search = trim($filters['search'] ?? '');

        $totals = ServiceRequest::query()
            ->selectRaw('status, COUNT(*) as total')
            ->groupBy('status')
            ->pluck('total', 'status');

        $statusCounts = [
            ServiceRequest::STATUS_PENDING => (int) ($totals[ServiceRequest::STATUS_PENDING] ?? 0),
            ServiceRequest::STATUS_AWAITING_PAYMENT => (int) ($totals[ServiceRequest::STATUS_AWAITING_PAYMENT] ?? 0),
            ServiceRequest::STATUS_COMPLETED => (int) ($totals[ServiceRequest::STATUS_COMPLETED] ?? 0),
            ServiceRequest::STATUS_DECLINED => (int) ($totals[ServiceRequest::STATUS_DECLINED] ?? 0),
        ];

        $query = ServiceRequest::query()->with(['resident', 'certificate', 'blotter', 'latestPayment']);

        if ($search !== '') {
            $parsed = PickupPassParser::parse($search);
            $query->where(function (Builder $outer) use ($search, $parsed): void {
                if ($parsed['request_id'] !== null) {
                    $outer->orWhereKey($parsed['request_id']);
                }
                if ($parsed['certificate_id'] !== null) {
                    $outer->orWhere('certificate_id', $parsed['certificate_id']);
                }
                if ($parsed['numeric_id'] !== null) {
                    $outer->orWhereKey($parsed['numeric_id'])
                        ->orWhere('certificate_id', $parsed['numeric_id']);
                }

                $outer->orWhere('certificate_type', 'like', "%{$search}%")
                    ->orWhere('purpose', 'like', "%{$search}%")
                    ->orWhereHas('payments', function (Builder $payQuery) use ($search): void {
                        $payQuery->where('receipt_number', 'like', "%{$search}%")
                            ->orWhere('provider_reference', 'like', "%{$search}%");
                    })
                    ->orWhereHas('resident', function (Builder $resQuery) use ($search): void {
                        $terms = preg_split('/\s+/', $search) ?: [];
                        foreach ($terms as $term) {
                            $resQuery->where(function (Builder $nameQuery) use ($term): void {
                                $nameQuery->where('first_name', 'like', "%{$term}%")
                                    ->orWhere('middle_name', 'like', "%{$term}%")
                                    ->orWhere('last_name', 'like', "%{$term}%");
                            });
                        }
                    });
            });
        } else {
            $query->where('status', $status);
        }

        $requests = $query->latest()->paginate(10)->withQueryString();

        $liveSignature = LiveSignatures::staffServiceRequests();

        return view('service-requests.staff.index', compact('requests', 'status', 'statusCounts', 'search', 'liveSignature'));
    }

    public function verifyPickupPass(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'code' => 'required|string|max:255',
        ]);

        $parsed = PickupPassParser::parse($validated['code']);
        $raw = $parsed['raw'];
        $serviceRequest = null;
        $certificate = null;

        if ($parsed['request_id'] !== null) {
            $serviceRequest = ServiceRequest::query()
                ->with(['resident', 'certificate.releaser', 'latestPayment'])
                ->find($parsed['request_id']);
        } elseif ($parsed['certificate_id'] !== null) {
            $certificate = Certificate::query()
                ->with(['resident', 'releaser', 'serviceRequest.latestPayment'])
                ->find($parsed['certificate_id']);
            $serviceRequest = $certificate?->serviceRequest;
        } elseif ($parsed['numeric_id'] !== null) {
            $serviceRequest = ServiceRequest::query()
                ->with(['resident', 'certificate.releaser', 'latestPayment'])
                ->find($parsed['numeric_id']);
            if ($serviceRequest === null) {
                $certificate = Certificate::query()
                    ->with(['resident', 'releaser', 'serviceRequest.latestPayment'])
                    ->find($parsed['numeric_id']);
                $serviceRequest = $certificate?->serviceRequest;
            }
        } else {
            $payment = Payment::query()
                ->with(['serviceRequest.resident', 'serviceRequest.certificate.releaser', 'serviceRequest.latestPayment'])
                ->where('receipt_number', $raw)
                ->orWhere('provider_reference', $raw)
                ->latest('id')
                ->first();
            $serviceRequest = $payment?->serviceRequest;
        }

        if ($serviceRequest !== null) {
            $certificate ??= $serviceRequest->certificate;
            $payment = $serviceRequest->latestPayment;
            $feeAmount = (float) ($serviceRequest->fee_amount ?? 0);

            return response()->json([
                'found' => true,
                'kind' => 'service_request',
                'request_id' => $serviceRequest->id,
                'request_reference' => $serviceRequest->referenceCode(),
                'certificate_id' => $certificate?->id,
                'certificate_control' => $certificate ? '#'.$certificate->controlNumber() : null,
                'status' => $serviceRequest->status,
                'document_type' => $serviceRequest->type === ServiceRequest::TYPE_CERTIFICATE
                    ? ($serviceRequest->certificate_type ?? 'Barangay Certificate')
                    : 'Blotter report',
                'purpose' => $serviceRequest->type === ServiceRequest::TYPE_CERTIFICATE
                    ? $serviceRequest->purpose
                    : $serviceRequest->incident,
                'resident_name' => $serviceRequest->resident?->full_name ?? 'Resident record unavailable',
                'resident_address' => $serviceRequest->resident?->address ?? 'Barangay Kay-Anlog',
                'fee_label' => $feeAmount > 0 ? '₱'.number_format($feeAmount, 2) : 'Free',
                'payment_method' => $payment
                    ? ($payment->provider === Payment::PROVIDER_CASH ? 'Cash at Barangay Hall' : 'PayPal')
                    : ($feeAmount > 0 ? 'Not selected yet' : 'Free'),
                'payment_status' => $payment ? ucfirst($payment->status) : ($feeAmount > 0 ? 'Unpaid' : 'Not required'),
                'receipt_number' => $payment?->receipt_number,
                'paid_at' => $payment?->paid_at?->timezone('Asia/Manila')->format('M j, Y · g:i A'),
                'date_issued' => $certificate?->date_issued?->format('M j, Y'),
                'is_released' => $certificate?->isReleased() ?? false,
                'released_at' => $certificate?->released_at?->timezone('Asia/Manila')->format('M j, Y · g:i A'),
                'released_by' => $certificate?->releaser?->name,
                'claimed_by' => $certificate?->claimed_by,
                'print_count' => $certificate?->print_count ?? 0,
                'last_printed_at' => $certificate?->last_printed_at?->timezone('Asia/Manila')->format('M j, Y · g:i A'),
                'certificate_url' => $certificate ? route('certificates.show', $certificate) : null,
                'release_url' => $certificate && ! $certificate->isReleased() ? route('certificates.release', $certificate) : null,
                'request_url' => route('service-requests.show', $serviceRequest),
            ]);
        }

        if ($certificate !== null) {
            return response()->json([
                'found' => true,
                'kind' => 'certificate',
                'request_id' => null,
                'request_reference' => 'Walk-in Issuance',
                'certificate_id' => $certificate->id,
                'certificate_control' => '#'.$certificate->controlNumber(),
                'status' => $certificate->isReleased() ? 'Released' : 'Issued',
                'document_type' => $certificate->certificate_type,
                'purpose' => $certificate->purpose,
                'resident_name' => $certificate->resident?->full_name ?? 'Resident record unavailable',
                'resident_address' => $certificate->resident?->address ?? 'Barangay Kay-Anlog',
                'fee_label' => (float) $certificate->fee > 0 ? '₱'.number_format((float) $certificate->fee, 2) : 'Free',
                'payment_method' => 'Walk-in / Counter',
                'payment_status' => 'Issued',
                'receipt_number' => null,
                'paid_at' => null,
                'date_issued' => $certificate->date_issued?->format('M j, Y'),
                'is_released' => $certificate->isReleased(),
                'released_at' => $certificate->released_at?->timezone('Asia/Manila')->format('M j, Y · g:i A'),
                'released_by' => $certificate->releaser?->name,
                'claimed_by' => $certificate->claimed_by,
                'print_count' => $certificate->print_count,
                'last_printed_at' => $certificate->last_printed_at?->timezone('Asia/Manila')->format('M j, Y · g:i A'),
                'certificate_url' => route('certificates.show', $certificate),
                'release_url' => ! $certificate->isReleased() ? route('certificates.release', $certificate) : null,
                'request_url' => null,
            ]);
        }

        return response()->json([
            'found' => false,
            'message' => 'No matching request, certificate, or receipt was found for "'.$raw.'".',
        ]);
    }

    public function indexLiveStatus(): JsonResponse
    {
        $totals = ServiceRequest::query()
            ->selectRaw('status, COUNT(*) as total')
            ->groupBy('status')
            ->pluck('total', 'status');

        $counts = [
            ServiceRequest::STATUS_PENDING => (int) ($totals[ServiceRequest::STATUS_PENDING] ?? 0),
            ServiceRequest::STATUS_AWAITING_PAYMENT => (int) ($totals[ServiceRequest::STATUS_AWAITING_PAYMENT] ?? 0),
            ServiceRequest::STATUS_COMPLETED => (int) ($totals[ServiceRequest::STATUS_COMPLETED] ?? 0),
            ServiceRequest::STATUS_DECLINED => (int) ($totals[ServiceRequest::STATUS_DECLINED] ?? 0),
        ];

        return response()->json([
            'counts' => $counts,
            'updated_at' => (string) (ServiceRequest::query()->max('updated_at') ?? ''),
            'signature' => LiveSignatures::staffServiceRequests(),
        ]);
    }

    public function show(ServiceRequest $serviceRequest, ServiceRequestEligibilityChecker $eligibilityChecker): View
    {
        $serviceRequest->load(['resident.household', 'resident.user', 'reviewer', 'certificate', 'blotter', 'latestPayment.recorder']);
        $certificateFee = $serviceRequest->type === ServiceRequest::TYPE_CERTIFICATE
            ? CertificateFees::amountFor($serviceRequest->certificate_type)
            : null;
        $eligibility = $eligibilityChecker->evaluate($serviceRequest);

        return view('service-requests.staff.show', compact('serviceRequest', 'certificateFee', 'eligibility'));
    }

    public function liveStatus(ServiceRequest $serviceRequest): JsonResponse
    {
        $serviceRequest->load('latestPayment');
        $payment = $serviceRequest->latestPayment;

        return response()->json([
            'status' => $serviceRequest->status,
            'payment_provider' => $payment?->provider,
            'payment_status' => $payment?->status,
            'receipt_number' => $payment?->receipt_number,
            'certificate_id' => $serviceRequest->certificate_id,
            'signature' => LiveSignatures::staffServiceRequest($serviceRequest),
            'done' => in_array($serviceRequest->status, [ServiceRequest::STATUS_COMPLETED, ServiceRequest::STATUS_DECLINED], true),
        ]);
    }

    public function review(ReviewServiceRequest $request, ServiceRequest $serviceRequest): RedirectResponse
    {
        Gate::authorize('review', $serviceRequest);

        $validated = $request->validated();
        $outcome = DB::transaction(function () use ($request, $serviceRequest, $validated): string {
            $lockedRequest = ServiceRequest::query()
                ->with('resident')
                ->lockForUpdate()
                ->findOrFail($serviceRequest->id);

            if ($lockedRequest->status !== ServiceRequest::STATUS_PENDING) {
                return 'already-reviewed';
            }

            $result = [
                'status' => ServiceRequest::STATUS_DECLINED,
                'response_note' => $validated['response_note'] ?? null,
                'reviewed_by' => $request->user()->id,
                'reviewed_at' => now(),
            ];

            if ($validated['decision'] === 'complete' && $lockedRequest->type === ServiceRequest::TYPE_CERTIFICATE) {
                $feeAmount = CertificateFees::amountFor($lockedRequest->certificate_type);
                $result['fee_amount'] = $feeAmount;

                if ((float) $feeAmount > 0) {
                    $result['status'] = ServiceRequest::STATUS_AWAITING_PAYMENT;
                } else {
                    $certificate = Certificate::create([
                        'resident_id' => $lockedRequest->resident_id,
                        'certificate_type' => $lockedRequest->certificate_type,
                        'purpose' => $lockedRequest->purpose,
                        'fee' => 0,
                        'date_issued' => today(),
                    ]);
                    $result['status'] = ServiceRequest::STATUS_COMPLETED;
                    $result['certificate_id'] = $certificate->id;
                }
            } elseif ($validated['decision'] === 'complete' && $lockedRequest->type === ServiceRequest::TYPE_BLOTTER) {
                $blotter = Blotter::create([
                    'complainant' => $lockedRequest->resident->full_name,
                    'respondent' => $lockedRequest->respondent,
                    'incident' => $lockedRequest->incident,
                    'incident_date' => $lockedRequest->incident_date,
                    'status' => Blotter::STATUS_ACCEPTED,
                    'assigned_to' => $request->user()->id,
                    'accepted_at' => now(),
                ]);
                $blotter->updates()->create([
                    'user_id' => $request->user()->id,
                    'status' => Blotter::STATUS_ACCEPTED,
                    'message' => filled($validated['response_note'] ?? null)
                        ? $validated['response_note']
                        : 'Your blotter report has been accepted and logged for barangay mediation.',
                ]);
                $result['status'] = ServiceRequest::STATUS_COMPLETED;
                $result['blotter_id'] = $blotter->id;
            }

            $lockedRequest->update($result);

            return $result['status'] === ServiceRequest::STATUS_AWAITING_PAYMENT
                ? 'awaiting-payment'
                : ($validated['decision'] === 'complete' ? 'completed' : 'declined');
        });

        if ($outcome === 'already-reviewed') {
            return redirect()->route('service-requests.show', $serviceRequest)
                ->with('warning', 'This request has already been reviewed.');
        }

        $serviceRequest->refresh()->loadMissing('resident.user');
        $residentUser = $serviceRequest->resident?->user;
        $hasResidentEmail = filled($residentUser?->email);

        if ($hasResidentEmail) {
            SendServiceRequestReviewNotification::dispatch($serviceRequest->id, $outcome)
                ->onConnection('deferred')
                ->afterCommit();
        }

        if ($residentUser !== null) {
            $docTitle = $serviceRequest->type === ServiceRequest::TYPE_CERTIFICATE
                ? ($serviceRequest->certificate_type ?: 'Barangay Certificate')
                : 'Blotter Report';
            [$pushTitle, $pushBody] = match ($outcome) {
                'awaiting-payment' => [
                    'Request Approved — Ready for Payment',
                    "{$docTitle} (#{$serviceRequest->referenceCode()}) was approved. Settle the fee via Maya / QRPh, PayPal, or Cash.",
                ],
                'completed' => $serviceRequest->type === ServiceRequest::TYPE_CERTIFICATE
                    ? [
                        'Certificate Ready for Pickup',
                        "Your {$docTitle} (#{$serviceRequest->referenceCode()}) has been issued. Present your QR Pass at Window 2.",
                    ]
                    : [
                        'Blotter Request Accepted',
                        "Your blotter report (#{$serviceRequest->referenceCode()}) has been logged for barangay mediation.",
                    ],
                default => [
                    'Request Status Updated',
                    "Your {$docTitle} request (#{$serviceRequest->referenceCode()}) was declined. Open Kay-Anlog Connect to view staff notes.",
                ],
            };

            SendResidentPushNotification::dispatch(
                userId: $residentUser->id,
                title: $pushTitle,
                body: $pushBody,
                data: [
                    'type' => 'service_request',
                    'request_id' => $serviceRequest->id,
                    'status' => $serviceRequest->status,
                ],
            )->onConnection(app()->runningInConsole() ? 'sync' : 'deferred')->afterCommit();
        }

        if ($outcome === 'completed' && $serviceRequest->type === ServiceRequest::TYPE_BLOTTER && $serviceRequest->blotter_id !== null) {
            return redirect()->route('blotters.show', $serviceRequest->blotter_id)
                ->with('success', $hasResidentEmail
                    ? 'Blotter accepted, recorded, and the resident was notified by email. You can schedule mediation or close the case below.'
                    : 'Blotter accepted and recorded. You can schedule mediation or close the case below.');
        }

        return redirect()->route('service-requests.show', $serviceRequest)
            ->with('success', match ($outcome) {
                'awaiting-payment' => $hasResidentEmail
                    ? 'Request approved and the resident was notified by email to proceed with PayPal or cash payment.'
                    : 'Request approved. The resident can now settle the fee via PayPal or cash.',
                'completed' => $hasResidentEmail
                    ? 'Request approved, official record created, and the resident was notified by email.'
                    : 'Request completed and the official record was created.',
                default => $hasResidentEmail
                    ? 'Request declined and the resident was notified by email.'
                    : 'Request declined. The resident can see your response.',
            });
    }
}
