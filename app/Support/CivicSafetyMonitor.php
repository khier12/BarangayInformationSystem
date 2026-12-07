<?php

namespace App\Support;

use Illuminate\Http\Client\Pool;
use Illuminate\Http\Client\Response;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Throwable;

class CivicSafetyMonitor
{
    public const CACHE_KEY = 'civic_safety.snapshot.v1';

    /** @return array<string, mixed> */
    public function snapshot(bool $forceRefresh = false): array
    {
        if (! config('civic_safety.live_fetch', true)) {
            return $this->emptySnapshot(live: false);
        }

        if ($forceRefresh) {
            Cache::forget(self::CACHE_KEY);
        }

        $ttl = max(60, (int) config('civic_safety.cache_ttl_seconds', 600));
        $cached = Cache::get(self::CACHE_KEY);
        if (is_array($cached)) {
            return $cached;
        }

        $snapshot = $this->fetchLiveSnapshot();
        $isComplete = ($snapshot['weather']['available'] ?? false) && ($snapshot['air_quality']['available'] ?? false);
        Cache::put(self::CACHE_KEY, $snapshot, $isComplete ? $ttl : 45);

        return $snapshot;
    }

    /** @return array<string, mixed> */
    private function fetchLiveSnapshot(): array
    {
        $lat = (float) config('civic_safety.latitude', 14.178);
        $lon = (float) config('civic_safety.longitude', 121.148);
        $radiusKm = (int) config('civic_safety.earthquake_radius_km', 180);
        $minMag = (float) config('civic_safety.earthquake_min_magnitude', 2.5);
        $startTime = now('UTC')->subDays(max(1, (int) config('civic_safety.earthquake_lookback_days', 14)))->toDateString();

        $weatherUrl = sprintf(
            'https://api.open-meteo.com/v1/forecast?latitude=%s&longitude=%s&current=temperature_2m,relative_humidity_2m,apparent_temperature,precipitation,rain,weather_code,wind_speed_10m,wind_gusts_10m&daily=apparent_temperature_max,precipitation_probability_max,precipitation_sum&timezone=Asia%%2FManila&forecast_days=1',
            $lat,
            $lon,
        );
        $airUrl = sprintf(
            'https://air-quality-api.open-meteo.com/v1/air-quality?latitude=%s&longitude=%s&current=pm10,pm2_5,sulphur_dioxide,us_aqi&timezone=Asia%%2FManila',
            $lat,
            $lon,
        );
        $quakeUrl = sprintf(
            'https://earthquake.usgs.gov/fdsnws/event/1/query?format=geojson&latitude=%s&longitude=%s&maxradiuskm=%d&minmagnitude=%s&starttime=%s&limit=5&orderby=time',
            $lat,
            $lon,
            $radiusKm,
            $minMag,
            $startTime,
        );
        $newsUrl = 'https://news.google.com/rss/search?q=(%22walang+pasok%22+OR+%22class+suspension%22)+(Calamba+OR+Laguna)+when:3d&hl=en-PH&gl=PH&ceid=PH:en';

        try {
            $headers = ['User-Agent' => 'KayAnlogConnect/1.0 (+https://ka-connect.onrender.com)'];
            $responses = Http::pool(fn (Pool $pool): array => [
                $pool->as('weather')->withHeaders($headers)->acceptJson()->connectTimeout(5)->timeout(10)->retry(2, 250, throw: false)->get($weatherUrl),
                $pool->as('air')->withHeaders($headers)->acceptJson()->connectTimeout(5)->timeout(10)->retry(2, 250, throw: false)->get($airUrl),
                $pool->as('quakes')->withHeaders($headers)->acceptJson()->connectTimeout(5)->timeout(10)->get($quakeUrl),
                $pool->as('news')->withHeaders($headers + ['Accept' => 'application/rss+xml, application/xml, text/xml'])->connectTimeout(5)->timeout(10)->get($newsUrl),
            ]);
        } catch (Throwable $exception) {
            Log::warning('Civic safety API pool failed.', ['exception' => $exception::class]);

            return $this->emptySnapshot(live: false);
        }

        $weather = $this->parseWeather($responses['weather'] ?? null);
        if (! ($weather['available'] ?? false)) {
            $weather = $this->fetchFallbackWeather($lat, $lon);
        }
        $airQuality = $this->parseAirQuality($responses['air'] ?? null);
        $earthquakes = $this->parseEarthquakes($responses['quakes'] ?? null, $lat, $lon);
        $suspensionNews = $this->parseSuspensionNews($responses['news'] ?? null);

        $suggestedAlerts = $this->buildSuggestedAlerts($weather, $airQuality, $earthquakes, $suspensionNews);
        $overallLevel = $this->computeOverallLevel($weather, $airQuality, $earthquakes, $suspensionNews);

        return [
            'live' => $weather['available'] || $airQuality['available'] || $earthquakes['available'],
            'location' => (string) config('civic_safety.location_label', 'Barangay Kay-Anlog, Calamba City'),
            'latitude' => $lat,
            'longitude' => $lon,
            'updated_at' => now('Asia/Manila')->toIso8601String(),
            'overall_level' => $overallLevel,
            'overall_label' => match ($overallLevel) {
                'danger' => 'High Alert — Action Recommended',
                'warning' => 'Advisory Active — Stay Alert',
                default => 'Normal Civic Conditions',
            },
            'weather' => $weather,
            'air_quality' => $airQuality,
            'earthquakes' => $earthquakes,
            'suspension_news' => $suspensionNews,
            'suggested_alerts' => $suggestedAlerts,
        ];
    }

    /** @return array<string, mixed> */
    private function parseWeather(mixed $response): array
    {
        if (! $response instanceof Response || ! $response->successful()) {
            return ['available' => false, 'level' => 'ok', 'summary' => 'Weather feed temporarily unavailable.'];
        }

        $data = $response->json();
        if (! is_array($data) || ! is_array($data['current'] ?? null)) {
            return ['available' => false, 'level' => 'ok', 'summary' => 'Weather feed temporarily unavailable.'];
        }

        $current = $data['current'];
        $daily = is_array($data['daily'] ?? null) ? $data['daily'] : [];

        $tempC = round((float) ($current['temperature_2m'] ?? 0), 1);
        $humidity = (int) round((float) ($current['relative_humidity_2m'] ?? 0));
        $heatIndexC = round((float) ($current['apparent_temperature'] ?? $tempC), 1);
        $peakHeatIndexC = round((float) (data_get($daily, 'apparent_temperature_max.0') ?? $heatIndexC), 1);
        $rainMm = round((float) ($current['rain'] ?? $current['precipitation'] ?? 0), 1);
        $rainProbPct = (int) round((float) (data_get($daily, 'precipitation_probability_max.0') ?? 0));
        $windKmh = round((float) ($current['wind_speed_10m'] ?? 0), 1);
        $gustsKmh = round((float) ($current['wind_gusts_10m'] ?? $windKmh), 1);
        $weatherCode = (int) ($current['weather_code'] ?? 0);

        [$heatLevel, $heatCategory, $heatGuidance] = $this->classifyPagasaHeatIndex(max($heatIndexC, $peakHeatIndexC));
        $conditionLabel = $this->wmoConditionLabel($weatherCode);

        $rainLevel = 'ok';
        if ($rainMm >= 15.0 || $gustsKmh >= 62.0 || in_array($weatherCode, [95, 96, 99], true)) {
            $rainLevel = 'danger';
        } elseif ($rainMm >= 5.0 || $rainProbPct >= 75 || $gustsKmh >= 45.0) {
            $rainLevel = 'warning';
        }

        $level = $this->maxLevel($heatLevel, $rainLevel);

        return [
            'available' => true,
            'level' => $level,
            'temperature_c' => $tempC,
            'humidity_pct' => $humidity,
            'heat_index_c' => $heatIndexC,
            'peak_heat_index_c' => $peakHeatIndexC,
            'heat_category' => $heatCategory,
            'heat_guidance' => $heatGuidance,
            'rain_mm' => $rainMm,
            'rain_probability_pct' => $rainProbPct,
            'wind_kmh' => $windKmh,
            'wind_gusts_kmh' => $gustsKmh,
            'weather_code' => $weatherCode,
            'condition_label' => $conditionLabel,
            'summary' => sprintf(
                '%s · %.1f°C (feels like %.1f°C, peak %.1f°C · %s)',
                $conditionLabel,
                $tempC,
                $heatIndexC,
                $peakHeatIndexC,
                $heatCategory,
            ),
        ];
    }

    /** @return array<string, mixed> */
    private function fetchFallbackWeather(float $lat, float $lon): array
    {
        try {
            $response = Http::withHeaders(['User-Agent' => 'KayAnlogConnect/1.0'])
                ->acceptJson()
                ->connectTimeout(4)
                ->timeout(8)
                ->get(sprintf('https://wttr.in/%s,%s?format=j1', $lat, $lon));
        } catch (Throwable) {
            return ['available' => false, 'level' => 'ok', 'summary' => 'Weather feed temporarily unavailable.'];
        }

        if (! $response->successful()) {
            return ['available' => false, 'level' => 'ok', 'summary' => 'Weather feed temporarily unavailable.'];
        }

        $current = data_get($response->json(), 'current_condition.0');
        if (! is_array($current)) {
            return ['available' => false, 'level' => 'ok', 'summary' => 'Weather feed temporarily unavailable.'];
        }

        $tempC = round((float) ($current['temp_C'] ?? 0), 1);
        $humidity = (int) round((float) ($current['humidity'] ?? 0));
        $heatIndexC = round((float) ($current['FeelsLikeC'] ?? $tempC), 1);
        $peakHeatIndexC = max($heatIndexC, round((float) (data_get($response->json(), 'weather.0.maxtempC') ?? $heatIndexC), 1));
        $rainMm = round((float) ($current['precipMM'] ?? 0), 1);
        $rainProbPct = (int) round((float) (data_get($response->json(), 'weather.0.hourly.4.chanceofrain') ?? 0));
        $windKmh = round((float) ($current['windspeedKmph'] ?? 0), 1);
        $conditionLabel = trim((string) (data_get($current, 'weatherDesc.0.value') ?? 'Fair Weather'));

        [$heatLevel, $heatCategory, $heatGuidance] = $this->classifyPagasaHeatIndex(max($heatIndexC, $peakHeatIndexC));
        $rainLevel = $rainMm >= 15.0 ? 'danger' : ($rainMm >= 5.0 || $rainProbPct >= 75 ? 'warning' : 'ok');

        return [
            'available' => true,
            'level' => $this->maxLevel($heatLevel, $rainLevel),
            'temperature_c' => $tempC,
            'humidity_pct' => $humidity,
            'heat_index_c' => $heatIndexC,
            'peak_heat_index_c' => $peakHeatIndexC,
            'heat_category' => $heatCategory,
            'heat_guidance' => $heatGuidance,
            'rain_mm' => $rainMm,
            'rain_probability_pct' => $rainProbPct,
            'wind_kmh' => $windKmh,
            'wind_gusts_kmh' => $windKmh,
            'weather_code' => 0,
            'condition_label' => $conditionLabel !== '' ? $conditionLabel : 'Fair Weather',
            'summary' => sprintf(
                '%s · %.1f°C (feels like %.1f°C, peak %.1f°C · %s)',
                $conditionLabel !== '' ? $conditionLabel : 'Fair Weather',
                $tempC,
                $heatIndexC,
                $peakHeatIndexC,
                $heatCategory,
            ),
        ];
    }

    /** @return array<string, mixed> */
    private function parseAirQuality(mixed $response): array
    {
        if (! $response instanceof Response || ! $response->successful()) {
            return ['available' => false, 'level' => 'ok', 'category' => 'Unavailable', 'summary' => 'Air quality feed temporarily unavailable.'];
        }

        $data = $response->json();
        $current = is_array($data['current'] ?? null) ? $data['current'] : null;
        if ($current === null) {
            return ['available' => false, 'level' => 'ok', 'category' => 'Unavailable', 'summary' => 'Air quality feed temporarily unavailable.'];
        }

        $aqi = (int) round((float) ($current['us_aqi'] ?? 0));
        $pm25 = round((float) ($current['pm2_5'] ?? 0), 1);
        $pm10 = round((float) ($current['pm10'] ?? 0), 1);
        $so2 = round((float) ($current['sulphur_dioxide'] ?? 0), 1);

        if ($aqi > 150 || $so2 >= 350.0 || $pm25 >= 55.5) {
            $level = 'danger';
            $category = 'Unhealthy · Taal Vog Alert';
            $guidance = 'Avoid outdoor exposure, close windows, and wear an N95 mask if stepping outside.';
        } elseif ($aqi > 100 || $so2 >= 150.0 || $pm25 >= 35.5) {
            $level = 'warning';
            $category = 'Sensitive Groups · Elevated Particles';
            $guidance = 'Children, seniors, and residents with asthma should limit outdoor activity and monitor Taal updates.';
        } elseif ($aqi > 50) {
            $level = 'ok';
            $category = 'Moderate';
            $guidance = 'Acceptable air quality in Barangay Kay-Anlog with low sulfur dioxide levels.';
        } else {
            $level = 'ok';
            $category = 'Good';
            $guidance = 'Clean air conditions with no Taal volcanic smog detected in Kay-Anlog.';
        }

        return [
            'available' => true,
            'level' => $level,
            'us_aqi' => $aqi,
            'pm2_5' => $pm25,
            'pm10' => $pm10,
            'so2' => $so2,
            'category' => $category,
            'guidance' => $guidance,
            'summary' => sprintf('US AQI %d (%s) · PM2.5 %.1f · SO₂ %.1f µg/m³', $aqi, $category, $pm25, $so2),
        ];
    }

    /** @return array<string, mixed> */
    private function parseEarthquakes(mixed $response, float $originLat, float $originLon): array
    {
        if (! $response instanceof Response || ! $response->successful()) {
            return ['available' => false, 'level' => 'ok', 'count' => 0, 'items' => [], 'latest' => null];
        }

        $features = $response->json('features');
        if (! is_array($features)) {
            return ['available' => false, 'level' => 'ok', 'count' => 0, 'items' => [], 'latest' => null];
        }

        $items = [];
        $highestLevel = 'ok';

        foreach (array_slice($features, 0, 3) as $feature) {
            if (! is_array($feature)) {
                continue;
            }
            $props = is_array($feature['properties'] ?? null) ? $feature['properties'] : [];
            $coords = is_array(data_get($feature, 'geometry.coordinates')) ? data_get($feature, 'geometry.coordinates') : [];
            $mag = round((float) ($props['mag'] ?? 0), 1);
            $place = trim((string) ($props['place'] ?? 'Nearby Luzon'));
            $timeMs = is_numeric($props['time'] ?? null) ? (int) $props['time'] : null;
            $occurredAt = $timeMs !== null ? Carbon::createFromTimestampMs($timeMs, 'Asia/Manila') : null;
            $distanceKm = (count($coords) >= 2 && is_numeric($coords[0]) && is_numeric($coords[1]))
                ? (int) round($this->haversineKm($originLat, $originLon, (float) $coords[1], (float) $coords[0]))
                : null;
            $url = is_string($props['url'] ?? null) && str_starts_with($props['url'], 'https://') ? $props['url'] : null;

            $isRecent = $occurredAt !== null && $occurredAt->greaterThan(now('Asia/Manila')->subHours(24));
            if ($isRecent && $mag >= 5.0) {
                $highestLevel = $this->maxLevel($highestLevel, 'danger');
            } elseif ($isRecent && $mag >= 4.0 && ($distanceKm === null || $distanceKm <= 120)) {
                $highestLevel = $this->maxLevel($highestLevel, 'warning');
            }

            $items[] = [
                'magnitude' => $mag,
                'place' => $place,
                'distance_km' => $distanceKm,
                'occurred_at' => $occurredAt?->toIso8601String(),
                'occurred_human' => $occurredAt?->diffForHumans() ?? 'Recently',
                'url' => $url,
            ];
        }

        return [
            'available' => true,
            'level' => $highestLevel,
            'count' => count($items),
            'latest' => $items[0] ?? null,
            'items' => $items,
        ];
    }

    /** @return array<string, mixed> */
    private function parseSuspensionNews(mixed $response): array
    {
        if (! $response instanceof Response || ! $response->successful()) {
            return ['available' => false, 'detected' => false, 'items' => []];
        }

        $body = $response->body();
        if (trim($body) === '') {
            return ['available' => false, 'detected' => false, 'items' => []];
        }

        $previous = libxml_use_internal_errors(true);
        $xml = simplexml_load_string($body);
        libxml_clear_errors();
        libxml_use_internal_errors($previous);

        if ($xml === false || ! isset($xml->channel->item)) {
            return ['available' => true, 'detected' => false, 'items' => []];
        }

        $items = [];
        foreach ($xml->channel->item as $node) {
            $rawTitle = trim(html_entity_decode(strip_tags((string) $node->title), ENT_QUOTES | ENT_HTML5, 'UTF-8'));
            $link = trim((string) $node->link);
            $source = trim((string) ($node->source ?? 'Philippine News'));
            $pubDateRaw = trim((string) $node->pubDate);

            if ($rawTitle === '') {
                continue;
            }

            $lower = strtolower($rawTitle);
            $hasSuspensionKeyword = str_contains($lower, 'walang pasok')
                || str_contains($lower, 'class suspension')
                || str_contains($lower, 'suspend')
                || str_contains($lower, 'no classes')
                || str_contains($lower, 'shift to');
            $hasLocalKeyword = str_contains($lower, 'calamba')
                || str_contains($lower, 'laguna')
                || str_contains($lower, 'calabarzon')
                || str_contains($lower, 'region iv-a');

            if (! $hasSuspensionKeyword || ! $hasLocalKeyword) {
                continue;
            }

            $publishedAt = null;
            if ($pubDateRaw !== '') {
                try {
                    $publishedAt = Carbon::parse($pubDateRaw)->timezone('Asia/Manila');
                } catch (Throwable) {
                    $publishedAt = null;
                }
            }

            if ($publishedAt !== null && $publishedAt->lessThan(now('Asia/Manila')->subDays(3))) {
                continue;
            }

            $items[] = [
                'title' => $rawTitle,
                'source' => $source !== '' ? $source : 'Local News Feed',
                'url' => str_starts_with($link, 'https://') ? $link : null,
                'published_at' => $publishedAt?->toIso8601String(),
                'published_human' => $publishedAt?->diffForHumans() ?? 'Recent',
            ];

            if (count($items) >= 3) {
                break;
            }
        }

        return [
            'available' => true,
            'detected' => count($items) > 0,
            'items' => $items,
        ];
    }

    /**
     * @param  array<string, mixed>  $weather
     * @param  array<string, mixed>  $airQuality
     * @param  array<string, mixed>  $earthquakes
     * @param  array<string, mixed>  $suspensionNews
     * @return list<array<string, string|null>>
     */
    private function buildSuggestedAlerts(array $weather, array $airQuality, array $earthquakes, array $suspensionNews): array
    {
        $suggestions = [];

        if (($suspensionNews['detected'] ?? false) === true && ! empty($suspensionNews['items'][0])) {
            $first = $suspensionNews['items'][0];
            $suggestions[] = [
                'key' => 'news_suspension',
                'title' => 'Walang Pasok — Calamba / Laguna Class Suspension Alert',
                'category' => 'class_suspension',
                'severity' => 'danger',
                'affected_scope' => 'All Affected Levels · Calamba City / Brgy. Kay-Anlog',
                'source_label' => (string) ($first['source'] ?? 'Local News Feed'),
                'source_url' => is_string($first['url'] ?? null) ? $first['url'] : null,
                'message' => sprintf(
                    'Detected recent local suspension report: "%s". Parents and students in Barangay Kay-Anlog are advised to verify school announcements before commuting.',
                    $first['title'],
                ),
                'trigger_reason' => 'Auto-detected from Calamba / Laguna class suspension news feed.',
            ];
        }

        if (($weather['available'] ?? false) === true) {
            $peakHeat = (float) ($weather['peak_heat_index_c'] ?? 0);
            $rainMm = (float) ($weather['rain_mm'] ?? 0);
            $gusts = (float) ($weather['wind_gusts_kmh'] ?? 0);

            if ($peakHeat >= 42.0) {
                $suggestions[] = [
                    'key' => 'heat_danger',
                    'title' => sprintf('Extreme Heat Advisory (%.1f°C Heat Index) — Check Class Shifts', $peakHeat),
                    'category' => 'class_suspension',
                    'severity' => 'danger',
                    'affected_scope' => 'Students, Parents & Outdoor Workers · Brgy. Kay-Anlog',
                    'source_label' => 'Open-Meteo / PAGASA Heat Index Threshold',
                    'source_url' => null,
                    'message' => sprintf(
                        'Heat index in Barangay Kay-Anlog is forecast to reach %.1f°C (PAGASA Danger level). Watch for school shift-to-modular announcements, stay hydrated, and limit midday outdoor exposure.',
                        $peakHeat,
                    ),
                    'trigger_reason' => sprintf('Peak heat index %.1f°C reached PAGASA Danger threshold (≥42°C).', $peakHeat),
                ];
            }

            if ($rainMm >= 10.0 || $gusts >= 55.0) {
                $suggestions[] = [
                    'key' => 'heavy_rain',
                    'title' => 'Heavy Rainfall & Wind Advisory in Barangay Kay-Anlog',
                    'category' => 'weather',
                    'severity' => $rainMm >= 15.0 || $gusts >= 62.0 ? 'danger' : 'warning',
                    'affected_scope' => 'Low-lying Puroks & Commuters · Brgy. Kay-Anlog',
                    'source_label' => 'Open-Meteo Live Weather Sensor',
                    'source_url' => null,
                    'message' => sprintf(
                        'Live sensor recorded %.1f mm rainfall and %.1f km/h wind gusts in Barangay Kay-Anlog. Expect slippery roads and watch for possible class suspension updates.',
                        $rainMm,
                        $gusts,
                    ),
                    'trigger_reason' => sprintf('Live rainfall %.1f mm or gusts %.1f km/h exceeded safety threshold.', $rainMm, $gusts),
                ];
            }
        }

        if (($airQuality['available'] ?? false) === true && in_array($airQuality['level'] ?? 'ok', ['warning', 'danger'], true)) {
            $suggestions[] = [
                'key' => 'taal_vog',
                'title' => 'Taal Vog / Air Quality Advisory in Barangay Kay-Anlog',
                'category' => 'taal_vog',
                'severity' => (string) $airQuality['level'],
                'affected_scope' => 'All Residents (Especially Children & Seniors) · Brgy. Kay-Anlog',
                'source_label' => 'Open-Meteo Air Quality Monitor',
                'source_url' => null,
                'message' => sprintf(
                    'Elevated air particulates detected in Kay-Anlog (US AQI %d, PM2.5 %.1f µg/m³, SO₂ %.1f µg/m³). %s',
                    (int) ($airQuality['us_aqi'] ?? 0),
                    (float) ($airQuality['pm2_5'] ?? 0),
                    (float) ($airQuality['so2'] ?? 0),
                    (string) ($airQuality['guidance'] ?? 'Wear an N95 mask outdoors.'),
                ),
                'trigger_reason' => sprintf('US AQI %d / SO₂ %.1f µg/m³ crossed Taal Vog watch threshold.', (int) ($airQuality['us_aqi'] ?? 0), (float) ($airQuality['so2'] ?? 0)),
            ];
        }

        if (($earthquakes['available'] ?? false) === true && in_array($earthquakes['level'] ?? 'ok', ['warning', 'danger'], true) && is_array($earthquakes['latest'] ?? null)) {
            $eq = $earthquakes['latest'];
            $suggestions[] = [
                'key' => 'earthquake',
                'title' => sprintf('Earthquake Safety Check — M%.1f Detected Nearby', (float) $eq['magnitude']),
                'category' => 'earthquake',
                'severity' => (string) $earthquakes['level'],
                'affected_scope' => 'All Households & Schools · Brgy. Kay-Anlog',
                'source_label' => 'USGS Seismic Feed',
                'source_url' => is_string($eq['url'] ?? null) ? $eq['url'] : null,
                'message' => sprintf(
                    'A Magnitude %.1f earthquake was detected %s (%s). Inspect structures for cracks, stay alert for aftershocks, and contact Barangay Tanod for emergency assistance.',
                    (float) $eq['magnitude'],
                    (string) $eq['place'],
                    (string) $eq['occurred_human'],
                ),
                'trigger_reason' => sprintf('Recent M%.1f seismic event recorded within 180 km of Calamba.', (float) $eq['magnitude']),
            ];
        }

        return $suggestions;
    }

    /**
     * @param  array<string, mixed>  $weather
     * @param  array<string, mixed>  $airQuality
     * @param  array<string, mixed>  $earthquakes
     * @param  array<string, mixed>  $suspensionNews
     */
    private function computeOverallLevel(array $weather, array $airQuality, array $earthquakes, array $suspensionNews): string
    {
        $level = 'ok';
        $level = $this->maxLevel($level, (string) ($weather['level'] ?? 'ok'));
        $level = $this->maxLevel($level, (string) ($airQuality['level'] ?? 'ok'));
        $level = $this->maxLevel($level, (string) ($earthquakes['level'] ?? 'ok'));

        if (($suspensionNews['detected'] ?? false) === true) {
            $level = $this->maxLevel($level, 'warning');
        }

        return $level;
    }

    /** @return array{0: string, 1: string, 2: string} */
    private function classifyPagasaHeatIndex(float $heatIndexC): array
    {
        if ($heatIndexC >= 52.0) {
            return ['danger', 'Extreme Danger', 'Heat stroke imminent. Immediate suspension of outdoor activities and in-person classes recommended.'];
        }
        if ($heatIndexC >= 42.0) {
            return ['danger', 'Danger', 'Heat cramps and exhaustion likely. Watch for DepEd/LGU shift-to-modular or class suspension advisories.'];
        }
        if ($heatIndexC >= 33.0) {
            return ['warning', 'Extreme Caution', 'Heat fatigue possible with prolonged exposure. Drink water regularly and take shade breaks.'];
        }
        if ($heatIndexC >= 27.0) {
            return ['ok', 'Caution', 'Warm tropical conditions. Stay hydrated when commuting or working outdoors.'];
        }

        return ['ok', 'Normal', 'Comfortable temperatures across Barangay Kay-Anlog.'];
    }

    private function wmoConditionLabel(int $code): string
    {
        return match (true) {
            $code === 0 => 'Clear Sky',
            in_array($code, [1, 2], true) => 'Partly Cloudy',
            $code === 3 => 'Overcast',
            in_array($code, [45, 48], true) => 'Foggy / Hazy',
            in_array($code, [51, 53, 55, 56, 57], true) => 'Light Drizzle',
            in_array($code, [61, 63, 80, 81], true) => 'Rain Showers',
            in_array($code, [65, 66, 67, 82], true) => 'Heavy Rain',
            in_array($code, [95, 96, 99], true) => 'Thunderstorm',
            default => 'Fair Weather',
        };
    }

    private function maxLevel(string $a, string $b): string
    {
        $rank = ['ok' => 0, 'warning' => 1, 'danger' => 2];

        return ($rank[$b] ?? 0) > ($rank[$a] ?? 0) ? $b : $a;
    }

    private function haversineKm(float $lat1, float $lon1, float $lat2, float $lon2): float
    {
        $earthKm = 6371.0;
        $dLat = deg2rad($lat2 - $lat1);
        $dLon = deg2rad($lon2 - $lon1);
        $a = sin($dLat / 2) ** 2 + cos(deg2rad($lat1)) * cos(deg2rad($lat2)) * sin($dLon / 2) ** 2;

        return $earthKm * 2 * atan2(sqrt($a), sqrt(1 - $a));
    }

    /** @return array<string, mixed> */
    private function emptySnapshot(bool $live): array
    {
        return [
            'live' => $live,
            'location' => (string) config('civic_safety.location_label', 'Barangay Kay-Anlog, Calamba City'),
            'latitude' => (float) config('civic_safety.latitude', 14.178),
            'longitude' => (float) config('civic_safety.longitude', 121.148),
            'updated_at' => now('Asia/Manila')->toIso8601String(),
            'overall_level' => 'ok',
            'overall_label' => 'Normal Civic Conditions',
            'weather' => ['available' => false, 'level' => 'ok', 'summary' => 'Weather sensor idle.'],
            'air_quality' => ['available' => false, 'level' => 'ok', 'category' => 'Unavailable', 'summary' => 'Air quality sensor idle.'],
            'earthquakes' => ['available' => false, 'level' => 'ok', 'count' => 0, 'items' => [], 'latest' => null],
            'suspension_news' => ['available' => false, 'detected' => false, 'items' => []],
            'suggested_alerts' => [],
        ];
    }
}
