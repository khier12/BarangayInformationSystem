<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\StoreIncidentReportRequest;
use App\Http\Resources\IncidentReportResource;
use App\Jobs\AnalyzeIncidentReportPhoto;
use App\Jobs\SendIncidentReportAlert;
use App\Models\IncidentReport;
use App\Support\IncidentAlertRecipients;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Throwable;

class IncidentReportController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $filters = $request->validate([
            'status' => 'nullable|in:Active,Submitted,Assigned,Responding,Resolved,Closed',
        ]);

        $status = $filters['status'] ?? null;
        $query = IncidentReport::query()
            ->where('resident_id', $request->user()->resident_id)
            ->with('updates.user');

        if ($status === 'Active') {
            $query->whereIn('status', IncidentReport::ACTIVE_STATUSES);
        } elseif ($status !== null) {
            $query->where('status', $status);
        }

        $reports = $query->latest('updated_at')->latest('id')->limit(50)->get();

        return response()->json([
            'incidents' => IncidentReportResource::collection($reports),
        ]);
    }

    public function show(Request $request, IncidentReport $incidentReport): JsonResponse
    {
        abort_unless($incidentReport->resident_id === $request->user()->resident_id, 404);

        $incidentReport->load(['updates.user', 'assignee']);

        return response()->json([
            'incident' => new IncidentReportResource($incidentReport),
        ]);
    }

    public function store(StoreIncidentReportRequest $request, IncidentAlertRecipients $alertRecipients): JsonResponse
    {
        $validated = $request->validated();
        $evidence = $request->file('evidence');
        $evidencePath = $evidence?->store('incident-reports', 'local');

        if ($evidence !== null && $evidencePath === false) {
            abort(500, 'The evidence file could not be saved. Please try again.');
        }

        try {
            $category = filled($validated['category'] ?? null)
                ? (string) $validated['category']
                : IncidentReport::inferCategory($validated['description'], $validated['location']);

            $report = DB::transaction(function () use ($request, $validated, $category, $evidence, $evidencePath): IncidentReport {
                $report = IncidentReport::create([
                    'resident_id' => $request->user()->resident_id,
                    'category' => $category,
                    'description' => $validated['description'],
                    'location' => $validated['location'],
                    'occurred_at' => filled($validated['occurred_at'] ?? null)
                        ? Carbon::createFromFormat('Y-m-d\TH:i', $validated['occurred_at'], 'Asia/Manila')->utc()
                        : now(),
                    'keep_identity_confidential' => (bool) ($validated['keep_identity_confidential'] ?? false),
                    'evidence_path' => $evidencePath,
                    'evidence_original_name' => $evidence?->getClientOriginalName(),
                    'evidence_mime' => $evidence?->getMimeType(),
                    'status' => IncidentReport::STATUS_SUBMITTED,
                    'suggested_team' => IncidentReport::CATEGORY_TEAMS[$category][1],
                ]);

                $report->updates()->create([
                    'status' => IncidentReport::STATUS_SUBMITTED,
                    'message' => 'Report received via Kay-Anlog Connect mobile app for staff review.',
                ]);

                return $report;
            });
        } catch (Throwable $exception) {
            if ($evidencePath) {
                Storage::disk('local')->delete($evidencePath);
            }

            throw $exception;
        }

        $hasAiPhoto = $report->evidence_path !== null
            && str_starts_with(strtolower((string) $report->evidence_mime), 'image/')
            && filled(config('services.nvidia.key'));

        if ($hasAiPhoto) {
            AnalyzeIncidentReportPhoto::dispatch($report->id, dispatchAlertAfter: true)
                ->onConnection('deferred')
                ->afterCommit();
        } elseif ($alertRecipients->hasConfiguredChannel($report->suggested_team)) {
            SendIncidentReportAlert::dispatch($report->id)->onConnection('deferred')->afterCommit();
        }

        $report->load('updates.user');

        return response()->json([
            'message' => "Your incident report was received. Reference: {$report->reference_number}.",
            'incident' => new IncidentReportResource($report),
        ], 201);
    }
}
