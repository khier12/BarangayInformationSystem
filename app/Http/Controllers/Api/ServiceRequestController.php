<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\PayMongo;
use App\Http\PayMongoPayments;
use App\Http\Requests\StoreResidentBlotterRequest;
use App\Http\Requests\StoreResidentCertificateRequest;
use App\Http\Resources\ServiceRequestResource;
use App\Models\Payment;
use App\Models\ServiceRequest;
use App\Support\CertificateFees;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class ServiceRequestController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $filters = $request->validate([
            'status' => 'nullable|in:Pending,Awaiting Payment,Completed,Declined',
            'type' => 'nullable|in:certificate,blotter',
        ]);

        $query = ServiceRequest::query()
            ->where('resident_id', $request->user()->resident_id)
            ->with(['latestPayment', 'certificate', 'blotter']);

        if (($filters['type'] ?? null) !== null) {
            $query->where('type', $filters['type']);
        }

        if (($filters['status'] ?? null) !== null) {
            $query->where('status', $filters['status']);
        }

        $requests = $query->latest('updated_at')->latest('id')->limit(50)->get();

        return response()->json([
            'requests' => ServiceRequestResource::collection($requests),
        ]);
    }

    public function show(Request $request, ServiceRequest $serviceRequest, PayMongo $gateway): JsonResponse
    {
        abort_unless($serviceRequest->resident_id === $request->user()->resident_id, 404);

        $serviceRequest->load(['latestPayment', 'certificate', 'blotter.updates']);

        return response()->json([
            'request' => new ServiceRequestResource($serviceRequest),
            'online_payment_available' => $gateway->isConfigured(),
        ]);
    }

    public function storeCertificate(StoreResidentCertificateRequest $request): JsonResponse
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

        $serviceRequest->load(['latestPayment', 'certificate', 'blotter']);

        return response()->json([
            'message' => 'Your document request has been submitted for verification.',
            'request' => new ServiceRequestResource($serviceRequest),
        ], 201);
    }

    public function storeBlotter(StoreResidentBlotterRequest $request): JsonResponse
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

        $serviceRequest->load(['latestPayment', 'certificate', 'blotter']);

        return response()->json([
            'message' => 'Your blotter report has been submitted for staff review.',
            'request' => new ServiceRequestResource($serviceRequest),
        ], 201);
    }

    public function selectCashPayment(Request $request, ServiceRequest $serviceRequest, PayMongoPayments $payments): JsonResponse
    {
        $this->authorizePayableRequest($request, $serviceRequest);

        $onlinePayment = $serviceRequest->payments()
            ->where('provider', Payment::PROVIDER_PAYMONGO_QRPH)
            ->where('status', Payment::STATUS_PENDING)
            ->latest('id')
            ->first();

        if ($onlinePayment !== null) {
            $payments->close($onlinePayment);
            if ($onlinePayment->status === Payment::STATUS_PAID) {
                $serviceRequest->refresh()->load(['latestPayment', 'certificate', 'blotter']);

                return response()->json([
                    'message' => 'Your online payment was confirmed and the certificate was issued.',
                    'request' => new ServiceRequestResource($serviceRequest),
                ]);
            }
        }

        $payment = DB::transaction(function () use ($serviceRequest): Payment {
            $lockedRequest = ServiceRequest::query()->lockForUpdate()->findOrFail($serviceRequest->id);
            abort_unless($lockedRequest->status === ServiceRequest::STATUS_AWAITING_PAYMENT, 422);

            $pending = $lockedRequest->payments()
                ->where('status', Payment::STATUS_PENDING)
                ->latest('id')
                ->first();

            if ($pending?->provider === Payment::PROVIDER_CASH) {
                return $pending;
            }

            if ($pending?->provider === Payment::PROVIDER_PAYMONGO_QRPH) {
                throw ValidationException::withMessages([
                    'payment' => ['An online checkout is still active. Please refresh before switching to cash.'],
                ]);
            }

            $pending?->update(['status' => Payment::STATUS_CANCELLED]);

            return $lockedRequest->payments()->create([
                'provider' => Payment::PROVIDER_CASH,
                'amount' => $lockedRequest->fee_amount,
                'status' => Payment::STATUS_PENDING,
            ]);
        });

        $serviceRequest->refresh()->load(['latestPayment', 'certificate', 'blotter']);

        return response()->json([
            'message' => $payment->wasRecentlyCreated
                ? 'Cash payment selected. Pay at Window 2 and present your Digital QR Pass.'
                : 'Your request is already set for cash payment.',
            'request' => new ServiceRequestResource($serviceRequest),
        ]);
    }

    public function startOnlinePayment(Request $request, ServiceRequest $serviceRequest, PayMongoPayments $payments): JsonResponse
    {
        $this->authorizePayableRequest($request, $serviceRequest);

        $payment = $payments->start($serviceRequest);
        $serviceRequest->refresh()->load(['latestPayment', 'certificate', 'blotter']);

        return response()->json([
            'message' => 'Online QRPh checkout session created.',
            'checkout_url' => $payment->checkout_url,
            'payment_public_id' => $payment->public_id,
            'request' => new ServiceRequestResource($serviceRequest),
        ]);
    }

    public function paymentStatus(Request $request, Payment $payment, PayMongoPayments $payments): JsonResponse
    {
        $payment->load('serviceRequest');
        abort_unless($payment->serviceRequest->resident_id === $request->user()->resident_id, 404);

        $checkingAvailable = true;
        try {
            $payments->synchronize($payment);
        } catch (ValidationException) {
            $checkingAvailable = false;
        }

        $payment->refresh();
        $serviceRequest = $payment->serviceRequest->fresh(['latestPayment', 'certificate', 'blotter']);

        return response()->json([
            'status' => $payment->status,
            'checking_available' => $checkingAvailable,
            'expires_at' => $payment->expires_at?->toIso8601String(),
            'request' => new ServiceRequestResource($serviceRequest),
        ]);
    }

    private function authorizePayableRequest(Request $request, ServiceRequest $serviceRequest): void
    {
        abort_unless($serviceRequest->resident_id === $request->user()->resident_id, 404);
        abort_unless(
            $serviceRequest->type === ServiceRequest::TYPE_CERTIFICATE
                && $serviceRequest->status === ServiceRequest::STATUS_AWAITING_PAYMENT
                && (float) $serviceRequest->fee_amount > 0,
            422,
            'This request is not currently awaiting payment.',
        );
    }
}
