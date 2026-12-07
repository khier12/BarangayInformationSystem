<?php

namespace App\Http\Controllers;

use App\Http\OnlinePayments;
use App\Http\Requests\StoreResidentBlotterRequest;
use App\Http\Requests\StoreResidentCertificateRequest;
use App\Models\ServiceRequest;
use App\Support\CertificateFees;
use App\Support\LiveSignatures;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\View\View;

class ResidentServiceRequestController extends Controller
{
    public function index(Request $request): View
    {
        $filters = $request->validate([
            'status' => 'nullable|in:Pending,Awaiting Payment,Completed,Declined',
            'type' => 'nullable|in:certificate,blotter',
        ]);
        $status = $filters['status'] ?? null;
        $type = $filters['type'] ?? null;
        $requestLabel = match ($type) {
            ServiceRequest::TYPE_CERTIFICATE => 'document requests',
            ServiceRequest::TYPE_BLOTTER => 'blotter requests',
            default => 'requests',
        };
        $query = ServiceRequest::query()->with(['certificate', 'blotter'])->where('resident_id', $request->user()->resident_id);

        if ($type !== null) {
            $query->where('type', $type);
        }

        if ($status !== null) {
            $query->where('status', $status);
        }

        $requests = $query->latest('updated_at')->latest('id')->paginate(10)->withQueryString();

        return view('service-requests.resident.index', compact('requests', 'status', 'type', 'requestLabel'));
    }

    public function createCertificate(): View
    {
        $certificateFees = CertificateFees::rates();

        return view('service-requests.resident.create-certificate', compact('certificateFees'));
    }

    public function storeCertificate(StoreResidentCertificateRequest $request): RedirectResponse
    {
        $validated = $request->validated();

        $serviceRequest = ServiceRequest::create([
            'resident_id' => $request->user()->resident_id,
            'type' => ServiceRequest::TYPE_CERTIFICATE,
            'certificate_type' => $validated['certificate_type'],
            'purpose' => $validated['purpose'],
            'fee_amount' => CertificateFees::amountFor($validated['certificate_type']),
            'status' => ServiceRequest::STATUS_PENDING,
        ]);

        return redirect()->route('account.requests.show', $serviceRequest)
            ->with('success', 'Your document request has been submitted for verification.');
    }

    public function createBlotter(): View
    {
        return view('service-requests.resident.create-blotter');
    }

    public function storeBlotter(StoreResidentBlotterRequest $request): RedirectResponse
    {
        $validated = $request->validated();

        $serviceRequest = ServiceRequest::create([
            'resident_id' => $request->user()->resident_id,
            'type' => ServiceRequest::TYPE_BLOTTER,
            'respondent' => trim($validated['respondent'] ?? '') ?: 'Unknown',
            'incident' => $validated['incident'],
            'incident_date' => $validated['incident_date'] ?? today('Asia/Manila')->toDateString(),
            'status' => ServiceRequest::STATUS_PENDING,
        ]);

        return redirect()->route('account.requests.show', $serviceRequest)
            ->with('success', 'Your blotter report has been submitted for staff review.');
    }

    public function show(Request $request, ServiceRequest $serviceRequest, OnlinePayments $payments): View
    {
        abort_unless($serviceRequest->resident_id === $request->user()->resident_id, 404);
        $serviceRequest->load(['blotter.updates', 'latestPayment', 'certificate']);
        $onlinePaymentAvailable = $payments->anyConfigured();
        $mayaPaymentAvailable = $payments->isConfigured(\App\Models\Payment::PROVIDER_MAYA);
        $paypalPaymentAvailable = $payments->isConfigured(\App\Models\Payment::PROVIDER_PAYPAL);

        return view('service-requests.resident.show', compact(
            'serviceRequest',
            'onlinePaymentAvailable',
            'mayaPaymentAvailable',
            'paypalPaymentAvailable',
        ));
    }

    public function liveStatus(Request $request, ServiceRequest $serviceRequest): JsonResponse
    {
        abort_unless($serviceRequest->resident_id === $request->user()->resident_id, 404);
        $serviceRequest->load(['latestPayment', 'blotter']);
        $payment = $serviceRequest->latestPayment;

        return response()->json([
            'status' => $serviceRequest->status,
            'payment_provider' => $payment?->provider,
            'payment_status' => $payment?->status,
            'receipt_number' => $payment?->receipt_number,
            'signature' => LiveSignatures::residentServiceRequest($serviceRequest),
            'done' => LiveSignatures::residentServiceRequestDone($serviceRequest),
        ]);
    }
}
