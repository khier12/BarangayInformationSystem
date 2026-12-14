<?php

namespace App\Support;

use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Throwable;

class PhilippineHolidayProvider
{
    /**
     * Built-in fallback list of fixed Philippine Regular & Special Non-Working Holidays
     * used only if the free Nager.Date API is temporarily unreachable.
     *
     * @var list<array{month_day: string, name: string, local_name: string}>
     */
    private const FALLBACK_NATIONAL_HOLIDAYS = [
        ['month_day' => '01-01', 'name' => "New Year's Day", 'local_name' => 'Bagong Taon'],
        ['month_day' => '04-09', 'name' => 'Day of Valor', 'local_name' => 'Araw ng Kagitingan'],
        ['month_day' => '05-01', 'name' => 'Labor Day', 'local_name' => 'Araw ng mga Manggagawa'],
        ['month_day' => '06-12', 'name' => 'Independence Day', 'local_name' => 'Araw ng Kalayaan'],
        ['month_day' => '08-21', 'name' => 'Ninoy Aquino Day', 'local_name' => 'Araw ng Kabayanihan ni Ninoy Aquino'],
        ['month_day' => '11-01', 'name' => "All Saints' Day", 'local_name' => 'Undas'],
        ['month_day' => '11-30', 'name' => 'Bonifacio Day', 'local_name' => 'Araw ni Bonifacio'],
        ['month_day' => '12-08', 'name' => 'Feast of the Immaculate Conception', 'local_name' => 'Kapistahan ng Imakulada Konsepsyon'],
        ['month_day' => '12-25', 'name' => 'Christmas Day', 'local_name' => 'Araw ng Pasko'],
        ['month_day' => '12-30', 'name' => 'Rizal Day', 'local_name' => 'Araw ng Kabayanihan ni Dr. Jose Rizal'],
    ];

    /**
     * Return official Philippine national holidays and Calamba/Laguna local holidays occurring
     * today or within the configured lookahead window in Asia/Manila time.
     *
     * @return list<array{
     *     date: string,
     *     date_label: string,
     *     name: string,
     *     local_name: ?string,
     *     scope: string,
     *     is_local_calamba: bool,
     *     is_today: bool,
     *     source_label: string,
     *     note: string,
     * }>
     */
    public function upcomingOrActiveHolidays(?Carbon $referenceDate = null, ?int $lookaheadDays = null): array
    {
        if (! config('civic_safety.holidays_enabled', true)) {
            return [];
        }

        $today = ($referenceDate?->copy() ?? now('Asia/Manila'))->timezone('Asia/Manila')->startOfDay();
        $windowDays = max(0, min(7, $lookaheadDays ?? (int) config('civic_safety.holiday_lookahead_days', 1)));

        $targetDates = [];
        for ($offset = 0; $offset <= $windowDays; $offset++) {
            $d = $today->copy()->addDays($offset);
            $targetDates[$d->toDateString()] = $d;
        }

        $years = array_values(array_unique(array_map(
            static fn (Carbon $date): int => $date->year,
            $targetDates,
        )));

        $matched = [];
        $seenKeys = [];

        foreach ($years as $year) {
            foreach ($this->nationalHolidaysForYear($year) as $holiday) {
                $dateStr = (string) ($holiday['date'] ?? '');
                if (! isset($targetDates[$dateStr])) {
                    continue;
                }

                $name = trim((string) ($holiday['name'] ?? ''));
                if ($name === '') {
                    continue;
                }

                $dedupKey = $dateStr.'|'.strtolower($name);
                if (isset($seenKeys[$dedupKey])) {
                    continue;
                }
                $seenKeys[$dedupKey] = true;

                $dateObj = $targetDates[$dateStr];
                $isToday = $dateStr === $today->toDateString();

                $matched[] = [
                    'date' => $dateStr,
                    'date_label' => $dateObj->format('F j, Y (l)'),
                    'name' => $name,
                    'local_name' => filled($holiday['localName'] ?? null) ? trim((string) $holiday['localName']) : null,
                    'scope' => 'Nationwide · All Levels & Public Offices · Brgy. Kay-Anlog, Calamba City',
                    'is_local_calamba' => false,
                    'is_today' => $isToday,
                    'source_label' => 'Official PH Holiday Calendar (Nager.Date)',
                    'note' => sprintf(
                        'Official Philippine public holiday (%s — %s). Classes and regular Barangay Hall operations are suspended.',
                        $name,
                        $dateObj->format('F j, Y'),
                    ),
                ];
            }

            foreach ((array) config('civic_safety.local_holidays', []) as $localHoliday) {
                if (! is_array($localHoliday)) {
                    continue;
                }
                $monthDay = trim((string) ($localHoliday['month_day'] ?? ''));
                $name = trim((string) ($localHoliday['name'] ?? ''));
                if ($monthDay === '' || $name === '') {
                    continue;
                }

                $dateStr = sprintf('%04d-%s', $year, $monthDay);
                if (! isset($targetDates[$dateStr])) {
                    continue;
                }

                $dedupKey = $dateStr.'|local|'.strtolower($name);
                if (isset($seenKeys[$dedupKey])) {
                    continue;
                }
                $seenKeys[$dedupKey] = true;

                $dateObj = $targetDates[$dateStr];
                $isToday = $dateStr === $today->toDateString();

                $matched[] = [
                    'date' => $dateStr,
                    'date_label' => $dateObj->format('F j, Y (l)'),
                    'name' => $name,
                    'local_name' => null,
                    'scope' => trim((string) ($localHoliday['scope'] ?? 'Calamba City / Province of Laguna · Brgy. Kay-Anlog')),
                    'is_local_calamba' => true,
                    'is_today' => $isToday,
                    'source_label' => 'Calamba City / Laguna Local Holiday Calendar',
                    'note' => trim((string) ($localHoliday['note'] ?? sprintf(
                        'Official Calamba City / Laguna local holiday (%s — %s).',
                        $name,
                        $dateObj->format('F j, Y'),
                    ))),
                ];
            }
        }

        usort($matched, static fn (array $a, array $b): int => strcmp($a['date'], $b['date']));

        return $matched;
    }

    /**
     * Fetch official Philippine public holidays for a calendar year via Nager.Date (cached 24 hours).
     *
     * @return list<array<string, mixed>>
     */
    public function nationalHolidaysForYear(int $year): array
    {
        $cacheKey = "civic_safety.ph_holidays.v1.{$year}";
        $cached = Cache::get($cacheKey);
        if (is_array($cached)) {
            return $cached;
        }

        try {
            $response = Http::withHeaders(['User-Agent' => 'KayAnlogConnect/1.0 (+https://ka-connect.onrender.com)'])
                ->acceptJson()
                ->connectTimeout(4)
                ->timeout(8)
                ->get("https://date.nager.at/api/v3/PublicHolidays/{$year}/PH");

            if ($response->successful() && is_array($response->json()) && $response->json() !== []) {
                $holidays = array_values(array_filter(
                    $response->json(),
                    static fn (mixed $item): bool => is_array($item) && filled($item['date'] ?? null) && filled($item['name'] ?? null),
                ));

                if ($holidays !== []) {
                    Cache::put($cacheKey, $holidays, now()->addHours(24));

                    return $holidays;
                }
            }
        } catch (Throwable) {
            // Fall back cleanly to built-in fixed PH regular holidays below.
        }

        $fallback = array_map(
            static fn (array $row): array => [
                'date' => sprintf('%04d-%s', $year, $row['month_day']),
                'name' => $row['name'],
                'localName' => $row['local_name'],
                'types' => ['Public'],
            ],
            self::FALLBACK_NATIONAL_HOLIDAYS,
        );

        Cache::put($cacheKey, $fallback, now()->addMinutes(30));

        return $fallback;
    }
}
