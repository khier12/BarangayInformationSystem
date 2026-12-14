<?php

namespace App\Http\Controllers;

use App\Http\Requests\UpdateIncidentReportRequest;
use App\Jobs\SendResidentPushNotification;
use App\Models\IncidentReport;
use App\Support\IncidentPhotoAnalyzer;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;
use Illuminate\Validation\Rule;
use Illuminate\View\View;
use RuntimeException;

class StaffIncidentReportController extends Controller
{
    public function index(Request $request): View
    {
        $filters = $request->validate([
            'status' => ['nullable', Rule::in([
                IncidentReport::STATUS_SUBMITTED,
                IncidentReport::STATUS_ASSIGNED,
                IncidentReport::STATUS_RESPONDING,
                IncidentReport::STATUS_RESOLVED,
                IncidentReport::STATUS_CLOSED,
            ])],
            'team' => ['nullable', Rule::in(array_keys(IncidentReport::TEAM_LABELS))],
            'search' => 'nullable|string|max:255',
        ]);
        $status = $filters['status'] ?? IncidentReport::STATUS_SUBMITTED;
        $team = $filters['team'] ?? null;
        $search = trim($filters['search'] ?? '');
        $query = IncidentReport::query()->with(['assignee', 'resident'])->where('status', $status);

        if ($team !== null) {
            $query->where('suggested_team', $team);
        }

        if ($search !== '') {
            $query->where(function ($query) use ($search): void {
                $query->where('reference_number', 'like', "%{$search}%")
                    ->orWhere('location', 'like', "%{$search}%");
            });
        }

        $reports = ($status === IncidentReport::STATUS_SUBMITTED
            ? $query->oldest()
            : $query->latest('updated_at')->latest('id'))
            ->paginate(10)
            ->withQueryString();
        $statusCounts = IncidentReport::query()->selectRaw('status, COUNT(*) as total')
            ->groupBy('status')->pluck('total', 'status');

        return view('incident-reports.staff.index', compact('reports', 'status', 'team', 'search', 'statusCounts'));
    }

    public function show(Request $request, IncidentReport $incidentReport, IncidentPhotoAnalyzer $photoAnalyzer): View
    {
        Gate::authorize('view', $incidentReport);

        $incidentReport->load(['resident', 'assignee', 'updates.user']);
        $canViewIdentity = Gate::allows('viewIdentity', $incidentReport);
        $canAnalyzePhoto = $photoAnalyzer->canAnalyze($incidentReport);
        $aiVisionConfigured = $photoAnalyzer->isConfigured();

        return view('incident-reports.staff.show', compact(
            'incidentReport',
            'canViewIdentity',
            'canAnalyzePhoto',
            'aiVisionConfigured',
        ));
    }

    public function analyzePhoto(Request $request, IncidentReport $incidentReport, IncidentPhotoAnalyzer $photoAnalyzer): RedirectResponse
    {
        Gate::authorize('view', $incidentReport);

        if (! $photoAnalyzer->isConfigured()) {
            return redirect()->route('incident-reports.show', $incidentReport)
                ->with('warning', 'NVIDIA Vision AI is not configured yet. Set NVIDIA_API_KEY in .env first.');
        }

        if (! $photoAnalyzer->canAnalyze($incidentReport)) {
            return redirect()->route('incident-reports.show', $incidentReport)
                ->with('warning', 'This incident report does not have an image photo available for AI visual analysis.');
        }

        try {
            $photoAnalyzer->analyzeAndPersist($incidentReport, refineRouting: true);
        } catch (RuntimeException $exception) {
            return redirect()->route('incident-reports.show', $incidentReport)
                ->with('warning', $exception->getMessage());
        }

        return redirect()->route('incident-reports.show', $incidentReport)
            ->with('success', 'AI visual inspection completed using NVIDIA Nemotron 3.5 Super VL 120B.');
    }

    public function update(UpdateIncidentReportRequest $request, IncidentReport $incidentReport): RedirectResponse
    {
        Gate::authorize('update', $incidentReport);

        $validated = $request->validated();
        $updated = DB::transaction(function () use ($request, $incidentReport, $validated): bool {
            $report = IncidentReport::query()->lockForUpdate()->findOrFail($incidentReport->id);
            $action = $validated['action'];

            if ($report->status === IncidentReport::STATUS_CLOSED) {
                return false;
            }

            if ($report->assigned_to !== null && $report->assigned_to !== $request->user()->id) {
                abort(403);
            }

            if ($action === 'accept') {
                if ($report->status !== IncidentReport::STATUS_SUBMITTED) {
                    return false;
                }

                $team = $validated['team'] ?? $report->suggested_team;
                $report->update([
                    'status' => IncidentReport::STATUS_ASSIGNED,
                    'assigned_team' => $team,
                    'assigned_to' => $request->user()->id,
                    'assigned_at' => now(),
                ]);
                $message = filled($validated['message'] ?? null)
                    ? $validated['message']
                    : 'Your report has been assigned to '.IncidentReport::TEAM_LABELS[$team].'.';
            } elseif ($action === 'respond') {
                if (! in_array($report->status, [IncidentReport::STATUS_SUBMITTED, IncidentReport::STATUS_ASSIGNED], true)) {
                    return false;
                }

                $team = $validated['team'] ?? $report->assigned_team ?? $report->suggested_team;
                $now = now();
                $report->update([
                    'status' => IncidentReport::STATUS_RESPONDING,
                    'assigned_team' => $team,
                    'assigned_to' => $report->assigned_to ?? $request->user()->id,
                    'assigned_at' => $report->assigned_at ?? $now,
                    'responding_at' => $now,
                ]);
                $message = filled($validated['message'] ?? null)
                    ? $validated['message']
                    : IncidentReport::TEAM_LABELS[$team].' are now responding to your report.';
            } elseif ($action === 'close') {
                $team = $validated['team'] ?? $report->assigned_team ?? $report->suggested_team;
                $now = now();
                $report->update([
                    'status' => IncidentReport::STATUS_CLOSED,
                    'assigned_team' => $team,
                    'assigned_to' => $report->assigned_to ?? $request->user()->id,
                    'assigned_at' => $report->assigned_at ?? $now,
                    'responding_at' => $report->responding_at ?? $now,
                    'resolved_at' => $report->resolved_at ?? $now,
                    'closed_at' => $now,
                ]);
                $message = filled($validated['message'] ?? null)
                    ? $validated['message']
                    : 'Barangay staff have resolved and closed your report.';
            } else {
                abort_unless($report->assigned_to === $request->user()->id, 403);
                $nextStatus = $report->nextStatus();

                if ($nextStatus === null) {
                    return false;
                }

                $timestamp = match ($nextStatus) {
                    IncidentReport::STATUS_RESPONDING => 'responding_at',
                    IncidentReport::STATUS_RESOLVED => 'resolved_at',
                    IncidentReport::STATUS_CLOSED => 'closed_at',
                };
                $report->update(['status' => $nextStatus, $timestamp => now()]);
                $message = filled($validated['message'] ?? null)
                    ? $validated['message']
                    : match ($nextStatus) {
                        IncidentReport::STATUS_RESPONDING => 'Barangay staff are responding to your report.',
                        IncidentReport::STATUS_RESOLVED => 'Barangay staff marked your report as resolved.',
                        IncidentReport::STATUS_CLOSED => 'Your report has been closed.',
                    };
            }

            $report->updates()->create([
                'user_id' => $request->user()->id,
                'status' => $report->status,
                'message' => $message,
            ]);

            $residentUserId = $report->resident()->with('user:id,resident_id')->first()?->user?->id;
            if ($residentUserId !== null) {
                SendResidentPushNotification::dispatch(
                    userId: $residentUserId,
                    title: "Online Sumbong: {$report->status}",
                    body: $message,
                    data: [
                        'type' => 'incident_report',
                        'incident_id' => $report->id,
                        'status' => $report->status,
                    ],
                )->onConnection(app()->runningInConsole() ? 'sync' : 'deferred')->afterCommit();
            }

            return true;
        });

        return redirect()->route('incident-reports.show', $incidentReport)
            ->with($updated ? 'success' : 'warning', $updated
                ? 'Incident report updated. The resident can see the new status and message.'
                : 'This report has already moved to another status.');
    }
}
