<?php

namespace App\Jobs;

use App\Models\BarangayAdvisory;
use App\Support\FirebaseCloudMessaging;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;

class SendCivicAdvisoryPushBlast implements ShouldQueue
{
    use Queueable;

    public int $tries = 1;

    public function __construct(
        public int $advisoryId,
    ) {}

    public function handle(FirebaseCloudMessaging $fcm): void
    {
        $advisory = BarangayAdvisory::query()->find($this->advisoryId);
        if ($advisory === null || ! $advisory->is_active) {
            return;
        }

        $prefix = $advisory->severity === BarangayAdvisory::SEVERITY_DANGER ? 'URGENT: ' : '';
        $fcm->sendToAllResidents(
            title: $prefix.$advisory->title,
            body: $advisory->message,
            data: [
                'type' => 'civic_advisory',
                'advisory_id' => $advisory->id,
                'category' => $advisory->category,
                'severity' => $advisory->severity,
            ],
            urgent: $advisory->severity === BarangayAdvisory::SEVERITY_DANGER
                || $advisory->category === BarangayAdvisory::CATEGORY_CLASS_SUSPENSION,
        );
    }
}
