<?php

namespace App\Support;

use App\Models\Blotter;
use App\Models\BlotterUpdate;
use App\Models\Certificate;
use App\Models\IncidentReport;
use App\Models\IncidentReportUpdate;
use App\Models\Payment;
use App\Models\ServiceRequest;

class LiveSignatures
{
    public static function staffDashboard(): string
    {
        return implode('|', [
            self::staffServiceRequests(),
            self::staffIncidentReports(),
            self::staffBlotters(),
            self::staffCertificates(),
        ]);
    }

    public static function staffServiceRequests(): string
    {
        $totals = ServiceRequest::query()
            ->selectRaw('status, COUNT(*) as total')
            ->groupBy('status')
            ->pluck('total', 'status');

        return implode('|', [
            (int) ($totals[ServiceRequest::STATUS_PENDING] ?? 0),
            (int) ($totals[ServiceRequest::STATUS_AWAITING_PAYMENT] ?? 0),
            (int) ($totals[ServiceRequest::STATUS_COMPLETED] ?? 0),
            (int) ($totals[ServiceRequest::STATUS_DECLINED] ?? 0),
            (int) (ServiceRequest::query()->max('id') ?? 0),
            (string) (ServiceRequest::query()->max('updated_at') ?? ''),
            (int) (Payment::query()->max('id') ?? 0),
            (string) (Payment::query()->max('updated_at') ?? ''),
        ]);
    }

    public static function staffServiceRequest(ServiceRequest $serviceRequest): string
    {
        $serviceRequest->loadMissing('latestPayment');
        $payment = $serviceRequest->latestPayment;

        return implode('|', [
            $serviceRequest->status,
            (string) ($payment?->provider ?? ''),
            (string) ($payment?->status ?? ''),
            (string) ($payment?->receipt_number ?? ''),
            (string) ($serviceRequest->certificate_id ?? ''),
            (string) ($serviceRequest->blotter_id ?? ''),
            (string) ($serviceRequest->updated_at?->toIso8601String() ?? ''),
        ]);
    }

    public static function staffIncidentReports(): string
    {
        $totals = IncidentReport::query()
            ->selectRaw('status, COUNT(*) as total')
            ->groupBy('status')
            ->pluck('total', 'status');

        return implode('|', [
            (int) ($totals[IncidentReport::STATUS_SUBMITTED] ?? 0),
            (int) ($totals[IncidentReport::STATUS_ASSIGNED] ?? 0),
            (int) ($totals[IncidentReport::STATUS_RESPONDING] ?? 0),
            (int) ($totals[IncidentReport::STATUS_RESOLVED] ?? 0),
            (int) ($totals[IncidentReport::STATUS_CLOSED] ?? 0),
            (int) (IncidentReport::query()->max('id') ?? 0),
            (string) (IncidentReport::query()->max('updated_at') ?? ''),
            (int) (IncidentReportUpdate::query()->max('id') ?? 0),
        ]);
    }

    public static function staffIncidentReport(IncidentReport $incidentReport): string
    {
        return implode('|', [
            $incidentReport->status,
            (string) ($incidentReport->assigned_team ?? ''),
            (string) ($incidentReport->assigned_to ?? ''),
            (string) $incidentReport->updates()->count(),
            (string) ($incidentReport->ai_analyzed_at?->toIso8601String() ?? ''),
            (string) ($incidentReport->updated_at?->toIso8601String() ?? ''),
        ]);
    }

    public static function staffBlotters(): string
    {
        return implode('|', [
            (string) Blotter::query()->count(),
            (int) (Blotter::query()->max('id') ?? 0),
            (string) (Blotter::query()->max('updated_at') ?? ''),
            (int) (BlotterUpdate::query()->max('id') ?? 0),
        ]);
    }

    public static function staffBlotter(Blotter $blotter): string
    {
        return implode('|', [
            $blotter->status,
            (string) ($blotter->assigned_to ?? ''),
            (string) ($blotter->hearing_at?->toIso8601String() ?? ''),
            (string) $blotter->updates()->count(),
            (string) ($blotter->updated_at?->toIso8601String() ?? ''),
        ]);
    }

    public static function staffCertificates(): string
    {
        return implode('|', [
            (string) Certificate::query()->count(),
            (int) (Certificate::query()->max('id') ?? 0),
            (string) (Certificate::query()->max('updated_at') ?? ''),
            (string) Certificate::query()->whereNotNull('released_at')->count(),
            (string) (int) Certificate::query()->sum('print_count'),
        ]);
    }

    public static function residentDashboard(int $residentId): string
    {
        return implode('|', [
            self::residentServiceRequests($residentId),
            self::residentIncidentReports($residentId),
        ]);
    }

    public static function residentServiceRequests(int $residentId): string
    {
        $requestQuery = ServiceRequest::query()->where('resident_id', $residentId);
        $paymentQuery = Payment::query()->whereIn(
            'service_request_id',
            ServiceRequest::query()->where('resident_id', $residentId)->select('id'),
        );
        $blotterQuery = Blotter::query()->whereIn(
            'id',
            ServiceRequest::query()->where('resident_id', $residentId)->whereNotNull('blotter_id')->select('blotter_id'),
        );

        return implode('|', [
            (string) (clone $requestQuery)->count(),
            (int) ((clone $requestQuery)->max('id') ?? 0),
            (string) ((clone $requestQuery)->max('updated_at') ?? ''),
            (int) ((clone $paymentQuery)->max('id') ?? 0),
            (string) ((clone $paymentQuery)->max('updated_at') ?? ''),
            (string) ((clone $blotterQuery)->max('updated_at') ?? ''),
        ]);
    }

    public static function residentServiceRequest(ServiceRequest $serviceRequest): string
    {
        $serviceRequest->loadMissing(['latestPayment', 'blotter', 'certificate']);
        $payment = $serviceRequest->latestPayment;
        $blotter = $serviceRequest->blotter;
        $certificate = $serviceRequest->certificate;

        return implode('|', [
            $serviceRequest->status,
            (string) ($payment?->provider ?? ''),
            (string) ($payment?->status ?? ''),
            (string) ($payment?->receipt_number ?? ''),
            (string) ($serviceRequest->certificate_id ?? ''),
            (string) ($certificate?->released_at?->toIso8601String() ?? ''),
            (string) ($serviceRequest->blotter_id ?? ''),
            (string) ($blotter?->status ?? ''),
            (string) ($blotter?->hearing_at?->toIso8601String() ?? ''),
            (string) ($blotter ? $blotter->updates()->count() : 0),
            (string) ($serviceRequest->updated_at?->toIso8601String() ?? ''),
        ]);
    }

    public static function residentServiceRequestDone(ServiceRequest $serviceRequest): bool
    {
        if ($serviceRequest->status === ServiceRequest::STATUS_DECLINED) {
            return true;
        }

        if ($serviceRequest->status !== ServiceRequest::STATUS_COMPLETED) {
            return false;
        }

        if ($serviceRequest->type === ServiceRequest::TYPE_BLOTTER) {
            $serviceRequest->loadMissing('blotter');
            $blotterStatus = $serviceRequest->blotter?->status;

            return in_array($blotterStatus, [Blotter::STATUS_SETTLED, Blotter::STATUS_DISMISSED], true);
        }

        return true;
    }

    public static function residentIncidentReports(int $residentId): string
    {
        $reportQuery = IncidentReport::query()->where('resident_id', $residentId);
        $updateQuery = IncidentReportUpdate::query()->whereIn(
            'incident_report_id',
            IncidentReport::query()->where('resident_id', $residentId)->select('id'),
        );

        return implode('|', [
            (string) (clone $reportQuery)->count(),
            (int) ((clone $reportQuery)->max('id') ?? 0),
            (string) ((clone $reportQuery)->max('updated_at') ?? ''),
            (int) ((clone $updateQuery)->max('id') ?? 0),
        ]);
    }

    public static function residentIncidentReport(IncidentReport $incidentReport): string
    {
        return implode('|', [
            $incidentReport->status,
            (string) ($incidentReport->assigned_team ?? ''),
            (string) $incidentReport->updates()->count(),
            (string) ($incidentReport->ai_analyzed_at?->toIso8601String() ?? ''),
            (string) ($incidentReport->updated_at?->toIso8601String() ?? ''),
        ]);
    }
}
