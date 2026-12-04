<?php

namespace App\Http\Controllers;

use App\Models\Blotter;
use App\Models\IncidentReport;
use App\Models\ServiceRequest;
use App\Support\LiveSignatures;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class LiveStatusController extends Controller
{
    public function staff(Request $request): JsonResponse
    {
        $scope = (string) $request->query('scope', '');
        $id = (int) $request->query('id', 0);

        return match ($scope) {
            'dashboard' => response()->json([
                'signature' => LiveSignatures::staffDashboard(),
                'done' => false,
            ]),
            'service-requests' => response()->json([
                'signature' => LiveSignatures::staffServiceRequests(),
                'done' => false,
            ]),
            'service-request' => $this->staffServiceRequest($id),
            'incident-reports' => response()->json([
                'signature' => LiveSignatures::staffIncidentReports(),
                'done' => false,
            ]),
            'incident-report' => $this->staffIncidentReport($id),
            'blotters' => response()->json([
                'signature' => LiveSignatures::staffBlotters(),
                'done' => false,
            ]),
            'blotter' => $this->staffBlotter($id),
            'certificates' => response()->json([
                'signature' => LiveSignatures::staffCertificates(),
                'done' => false,
            ]),
            default => abort(404),
        };
    }

    public function resident(Request $request): JsonResponse
    {
        $residentId = (int) $request->user()->resident_id;
        $scope = (string) $request->query('scope', '');
        $id = (int) $request->query('id', 0);

        return match ($scope) {
            'dashboard' => response()->json([
                'signature' => LiveSignatures::residentDashboard($residentId),
                'done' => false,
            ]),
            'requests' => response()->json([
                'signature' => LiveSignatures::residentServiceRequests($residentId),
                'done' => false,
            ]),
            'request' => $this->residentServiceRequest($residentId, $id),
            'incidents' => response()->json([
                'signature' => LiveSignatures::residentIncidentReports($residentId),
                'done' => false,
            ]),
            'incident' => $this->residentIncidentReport($residentId, $id),
            default => abort(404),
        };
    }

    private function staffServiceRequest(int $id): JsonResponse
    {
        $serviceRequest = ServiceRequest::query()->with('latestPayment')->findOrFail($id);

        return response()->json([
            'status' => $serviceRequest->status,
            'signature' => LiveSignatures::staffServiceRequest($serviceRequest),
            'done' => in_array($serviceRequest->status, [ServiceRequest::STATUS_COMPLETED, ServiceRequest::STATUS_DECLINED], true),
        ]);
    }

    private function staffIncidentReport(int $id): JsonResponse
    {
        $report = IncidentReport::query()->findOrFail($id);

        return response()->json([
            'status' => $report->status,
            'signature' => LiveSignatures::staffIncidentReport($report),
            'done' => $report->status === IncidentReport::STATUS_CLOSED,
        ]);
    }

    private function staffBlotter(int $id): JsonResponse
    {
        $blotter = Blotter::query()->findOrFail($id);

        return response()->json([
            'status' => $blotter->status,
            'signature' => LiveSignatures::staffBlotter($blotter),
            'done' => in_array($blotter->status, [Blotter::STATUS_SETTLED, Blotter::STATUS_DISMISSED], true),
        ]);
    }

    private function residentServiceRequest(int $residentId, int $id): JsonResponse
    {
        $serviceRequest = ServiceRequest::query()
            ->where('resident_id', $residentId)
            ->with(['latestPayment', 'blotter'])
            ->findOrFail($id);

        return response()->json([
            'status' => $serviceRequest->status,
            'signature' => LiveSignatures::residentServiceRequest($serviceRequest),
            'done' => LiveSignatures::residentServiceRequestDone($serviceRequest),
        ]);
    }

    private function residentIncidentReport(int $residentId, int $id): JsonResponse
    {
        $report = IncidentReport::query()
            ->where('resident_id', $residentId)
            ->findOrFail($id);

        return response()->json([
            'status' => $report->status,
            'signature' => LiveSignatures::residentIncidentReport($report),
            'done' => $report->status === IncidentReport::STATUS_CLOSED,
        ]);
    }
}
