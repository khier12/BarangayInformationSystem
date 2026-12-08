<?php

namespace App\Console\Commands;

use App\Models\BarangayAdvisory;
use App\Models\Blotter;
use App\Models\Certificate;
use App\Models\Household;
use App\Models\IncidentReport;
use App\Models\Payment;
use App\Models\Resident;
use App\Models\Sector;
use App\Models\ServiceRequest;
use Carbon\Exceptions\InvalidFormatException;
use Illuminate\Console\Command;
use Illuminate\Support\Carbon;

class GenerateDailyBarangaySummary extends Command
{
    protected $signature = 'barangay:daily-summary {--date= : Optional date (YYYY-MM-DD) in Asia/Manila timezone}';

    protected $description = 'Generate a daily operational summary of Barangay Kay-Anlog records, requests, incidents, and civic advisories';

    public function handle(): int
    {
        $dateInput = $this->option('date');

        try {
            $targetDate = filled($dateInput)
                ? Carbon::createFromFormat('Y-m-d', (string) $dateInput, 'Asia/Manila')->startOfDay()
                : Carbon::now('Asia/Manila')->startOfDay();
        } catch (InvalidFormatException) {
            $this->error('Invalid --date format. Expected YYYY-MM-DD (e.g. 2026-12-09).');

            return self::FAILURE;
        }

        $windowStart = $targetDate->copy()->utc();
        $windowEnd = $targetDate->copy()->endOfDay()->utc();

        $this->info('Barangay Kay-Anlog — Daily Operational Summary');
        $this->line('Report Date: '.$targetDate->format('F j, Y').' (Asia/Manila)');
        $this->newLine();

        $rows = [
            [
                'Registered Residents',
                Resident::query()->whereBetween('created_at', [$windowStart, $windowEnd])->count(),
                Resident::query()->count(),
            ],
            [
                'Households Recorded',
                Household::query()->whereBetween('created_at', [$windowStart, $windowEnd])->count(),
                Household::query()->count(),
            ],
            [
                'Service Requests Submitted',
                ServiceRequest::query()->whereBetween('created_at', [$windowStart, $windowEnd])->count(),
                ServiceRequest::query()->count(),
            ],
            [
                'Pending / Awaiting Payment Requests',
                ServiceRequest::query()
                    ->whereBetween('created_at', [$windowStart, $windowEnd])
                    ->whereIn('status', [ServiceRequest::STATUS_PENDING, ServiceRequest::STATUS_AWAITING_PAYMENT])
                    ->count(),
                ServiceRequest::query()
                    ->whereIn('status', [ServiceRequest::STATUS_PENDING, ServiceRequest::STATUS_AWAITING_PAYMENT])
                    ->count(),
            ],
            [
                'Certificates Issued',
                Certificate::query()->whereBetween('created_at', [$windowStart, $windowEnd])->count(),
                Certificate::query()->count(),
            ],
            [
                'Paid Collections (PHP)',
                'PHP '.number_format((float) Payment::query()
                    ->where('status', Payment::STATUS_PAID)
                    ->whereBetween('paid_at', [$windowStart, $windowEnd])
                    ->sum('amount'), 2),
                'PHP '.number_format((float) Payment::query()
                    ->where('status', Payment::STATUS_PAID)
                    ->sum('amount'), 2),
            ],
            [
                'Online Sumbong Incident Reports',
                IncidentReport::query()->whereBetween('created_at', [$windowStart, $windowEnd])->count(),
                IncidentReport::query()->count(),
            ],
            [
                'Blotter Cases Logged',
                Blotter::query()->whereBetween('created_at', [$windowStart, $windowEnd])->count(),
                Blotter::query()->count(),
            ],
            [
                'Active Civic Safety Advisories',
                BarangayAdvisory::query()
                    ->where('is_active', true)
                    ->whereBetween('created_at', [$windowStart, $windowEnd])
                    ->count(),
                BarangayAdvisory::query()->where('is_active', true)->count(),
            ],
        ];

        $this->table(['Operational Metric', 'On '.$targetDate->toDateString(), 'System Total'], $rows);

        $sectors = Sector::query()
            ->withCount('residents')
            ->orderBy('name')
            ->get();

        if ($sectors->isNotEmpty()) {
            $this->newLine();
            $this->info('Resident Sector Distribution (Many-to-Many RBIM Tagging)');
            $this->table(
                ['Sector', 'Slug', 'Tagged Residents'],
                $sectors->map(fn (Sector $sector): array => [
                    $sector->name,
                    $sector->slug,
                    $sector->residents_count,
                ])->all(),
            );
        }

        return self::SUCCESS;
    }
}
