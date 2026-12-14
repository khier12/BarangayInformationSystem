<?php

namespace App\Jobs;

use App\Models\IncidentReport;
use App\Support\IncidentAlertRecipients;
use App\Support\IncidentPhotoAnalyzer;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;
use Illuminate\Support\Facades\Log;
use Throwable;

class AnalyzeIncidentReportPhoto implements ShouldQueue
{
    use Queueable;

    public function __construct(
        public int $incidentReportId,
        public bool $dispatchAlertAfter = false,
    ) {}

    public function handle(IncidentPhotoAnalyzer $analyzer, IncidentAlertRecipients $alertRecipients): void
    {
        $report = IncidentReport::query()->find($this->incidentReportId);
        if ($report === null) {
            return;
        }

        try {
            if ($analyzer->isConfigured() && $analyzer->canAnalyze($report)) {
                $analyzer->analyzeAndPersist($report, refineRouting: true);
                $report->refresh();
            }
        } catch (Throwable $exception) {
            Log::warning('Deferred AI photo analysis for incident report failed.', [
                'incident_id' => $report->id,
                'exception' => $exception::class,
                'message' => $exception->getMessage(),
            ]);
        } finally {
            if ($this->dispatchAlertAfter && $alertRecipients->hasConfiguredChannel($report->suggested_team)) {
                SendIncidentReportAlert::dispatchSync($report->id);
            }
        }
    }
}
