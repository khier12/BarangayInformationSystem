<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

return new class extends Migration
{
    public function up(): void
    {
        if (DB::getDriverName() !== 'pgsql') {
            return;
        }

        DB::statement('ALTER TABLE public.barangay_advisories ENABLE ROW LEVEL SECURITY');
        DB::statement('ALTER TABLE public.mobile_device_tokens ENABLE ROW LEVEL SECURITY');

        $indexes = [
            'CREATE INDEX IF NOT EXISTS blotter_updates_blotter_id_idx ON public.blotter_updates (blotter_id)',
            'CREATE INDEX IF NOT EXISTS blotter_updates_user_id_idx ON public.blotter_updates (user_id)',
            'CREATE INDEX IF NOT EXISTS blotters_assigned_to_idx ON public.blotters (assigned_to)',
            'CREATE INDEX IF NOT EXISTS certificates_released_by_idx ON public.certificates (released_by)',
            'CREATE INDEX IF NOT EXISTS certificates_resident_id_idx ON public.certificates (resident_id)',
            'CREATE INDEX IF NOT EXISTS incident_alert_contact_changes_changed_by_idx ON public.incident_alert_contact_changes (changed_by)',
            'CREATE INDEX IF NOT EXISTS incident_alert_contacts_updated_by_idx ON public.incident_alert_contacts (updated_by)',
            'CREATE INDEX IF NOT EXISTS incident_report_updates_user_id_idx ON public.incident_report_updates (user_id)',
            'CREATE INDEX IF NOT EXISTS incident_reports_assigned_to_idx ON public.incident_reports (assigned_to)',
            'CREATE INDEX IF NOT EXISTS mobile_api_tokens_user_id_idx ON public.mobile_api_tokens (user_id)',
            'CREATE INDEX IF NOT EXISTS payments_recorded_by_idx ON public.payments (recorded_by)',
            'CREATE INDEX IF NOT EXISTS residents_household_id_idx ON public.residents (household_id)',
            'CREATE INDEX IF NOT EXISTS service_requests_blotter_id_idx ON public.service_requests (blotter_id)',
            'CREATE INDEX IF NOT EXISTS service_requests_certificate_id_idx ON public.service_requests (certificate_id)',
            'CREATE INDEX IF NOT EXISTS service_requests_reviewed_by_idx ON public.service_requests (reviewed_by)',
        ];

        foreach ($indexes as $sql) {
            DB::statement($sql);
        }
    }

    public function down(): void
    {
        // Security hardening and non-destructive FK indexes are intentionally kept on rollback.
    }
};
