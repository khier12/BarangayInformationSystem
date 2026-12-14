<?php

namespace App\Support;

use App\Models\CivicFeedAnalysis;
use Illuminate\Http\Client\Pool;
use Illuminate\Http\Client\Response;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Throwable;

class CivicSafetyMonitor
{
    public const CACHE_KEY = 'civic_safety.snapshot.v2';

    public const LAST_GOOD_QUAKES_CACHE_KEY = 'civic_safety.last_good_earthquakes.v1';

    public function __construct(
        private ?CivicAdvisoryAutoPublisher $autoPublisher = null,
        private ?WalangPasokAiClassifier $aiClassifier = null,
        private ?PhilippineHolidayProvider $holidayProvider = null,
    ) {}

    /** @return array<string, mixed> */
    public function snapshot(bool $forceRefresh = false, bool $dryRun = false, ?Carbon $referenceDate = null): array
    {
        if (! config('civic_safety.live_fetch', true)) {
            return $this->emptySnapshot(live: false);
        }

        if ($forceRefresh && ! $dryRun) {
            Cache::forget(self::CACHE_KEY);
        }

        $ttl = max(60, (int) config('civic_safety.cache_ttl_seconds', 600));
        if (! $dryRun && $referenceDate === null) {
            $cached = Cache::get(self::CACHE_KEY);
            if (is_array($cached)) {
                return $cached;
            }
        }

        $snapshot = $this->fetchLiveSnapshot(dryRun: $dryRun, referenceDate: $referenceDate);

        if (! $dryRun && $referenceDate === null) {
            $isComplete = ($snapshot['weather']['available'] ?? false)
                && ($snapshot['air_quality']['available'] ?? false)
                && ($snapshot['earthquakes']['available'] ?? false);
            Cache::put(self::CACHE_KEY, $snapshot, $isComplete ? $ttl : 45);
        }

        // Zero-touch automatic publishing when real suspension posts, holidays, or severe hazards are detected
        if (! $dryRun && config('civic_safety.auto_publish', true) && (! empty($snapshot['suggested_alerts']) || ! empty($snapshot['retraction_updates']))) {
            $publisher = $this->autoPublisher ?? app(CivicAdvisoryAutoPublisher::class);
            $snapshot['auto_published_count'] = $publisher->syncFromSnapshot($snapshot);
        }

        return $snapshot;
    }

    /** @return array<string, mixed> */
    private function fetchLiveSnapshot(bool $dryRun = false, ?Carbon $referenceDate = null): array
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

        $googleNewsUrl = 'https://news.google.com/rss/search?q=(%22walang+pasok%22+OR+%22class+suspension%22+OR+%22suspendido+ang+klase%22)+(Calamba+OR+Laguna+OR+CALABARZON)+when:3d&hl=en-PH&gl=PH&ceid=PH:en';
        $googleLguUrl = 'https://news.google.com/rss/search?q=(%22Sol+Aragones%22+OR+%22Provincial+Government+of+Laguna%22+OR+%22Laguna+PIO%22+OR+%22Ross+Rizal%22+OR+%22PIO+Calamba%22+OR+%22City+Government+of+Calamba%22+OR+%22DepEd+Calamba%22+OR+%22DepEd+Laguna%22)+(%22walang+pasok%22+OR+suspension+OR+classes+OR+suspendido+OR+%22may+pasok%22)+when:3d&hl=en-PH&gl=PH&ceid=PH:en';
        $googleHolidayUrl = 'https://news.google.com/rss/search?q=(%22special+non-working%22+OR+%22non-working+holiday%22+OR+%22proclamation%22)+(Calamba+OR+Laguna+OR+Malacanang)+when:5d&hl=en-PH&gl=PH&ceid=PH:en';
        $bingNewsUrl = 'https://www.bing.com/news/search?q=%22walang+pasok%22+(Calamba+OR+Laguna+OR+%22Sol+Aragones%22)&format=rss';
        $taalVolcanoUrl = 'https://news.google.com/rss/search?q=(%22Taal+Volcano%22+OR+%22Bulkang+Taal%22)+(%22Alert+Level%22+OR+eruption+OR+phreatic+OR+phreatomagmatic+OR+ashfall+OR+magmatic+OR+PHIVOLCS)+when:2d&hl=en-PH&gl=PH&ceid=PH:en';

        $socialRssUrls = array_values(array_filter(
            (array) config('civic_safety.social_rss_urls', []),
            static fn (mixed $u): bool => is_string($u) && str_starts_with($u, 'https://'),
        ));
        $fbPageId = trim((string) config('civic_safety.facebook.page_id', ''));
        $fbToken = trim((string) config('civic_safety.facebook.access_token', ''));

        $headers = ['User-Agent' => 'KayAnlogConnect/1.0 (+https://ka-connect.onrender.com)'];
        $rssHeaders = $headers + ['Accept' => 'application/rss+xml, application/xml, text/xml'];

        try {
            $responses = Http::pool(function (Pool $pool) use (
                $headers,
                $rssHeaders,
                $weatherUrl,
                $airUrl,
                $quakeUrl,
                $googleNewsUrl,
                $googleLguUrl,
                $googleHolidayUrl,
                $bingNewsUrl,
                $taalVolcanoUrl,
                $socialRssUrls,
                $fbPageId,
                $fbToken,
            ): array {
                $requests = [
                    $pool->as('weather')->withHeaders($headers)->acceptJson()->connectTimeout(5)->timeout(10)->retry(2, 250, throw: false)->get($weatherUrl),
                    $pool->as('air')->withHeaders($headers)->acceptJson()->connectTimeout(5)->timeout(10)->retry(2, 250, throw: false)->get($airUrl),
                    $pool->as('quakes')->withHeaders($headers)->acceptJson()->connectTimeout(5)->timeout(12)->retry(2, 250, throw: false)->get($quakeUrl),
                    $pool->as('news_google')->withHeaders($rssHeaders)->connectTimeout(4)->timeout(8)->get($googleNewsUrl),
                    $pool->as('news_lgu')->withHeaders($rssHeaders)->connectTimeout(4)->timeout(8)->get($googleLguUrl),
                    $pool->as('news_holiday')->withHeaders($rssHeaders)->connectTimeout(4)->timeout(8)->get($googleHolidayUrl),
                    $pool->as('news_bing')->withHeaders($rssHeaders)->connectTimeout(4)->timeout(8)->get($bingNewsUrl),
                    $pool->as('taal_volcano')->withHeaders($rssHeaders)->connectTimeout(4)->timeout(8)->get($taalVolcanoUrl),
                ];

                foreach (array_slice($socialRssUrls, 0, 3) as $idx => $rssUrl) {
                    $requests[] = $pool->as("social_rss_{$idx}")->withHeaders($rssHeaders)->connectTimeout(4)->timeout(8)->get($rssUrl);
                }

                if ($fbPageId !== '' && $fbToken !== '') {
                    $requests[] = $pool->as('facebook_page')
                        ->withHeaders($headers)
                        ->acceptJson()
                        ->connectTimeout(4)
                        ->timeout(8)
                        ->get("https://graph.facebook.com/v21.0/{$fbPageId}/posts", [
                            'fields' => 'id,message,created_time,permalink_url',
                            'limit' => 10,
                            'access_token' => $fbToken,
                        ]);
                }

                return $requests;
            });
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
        if ($earthquakes['available'] ?? false) {
            Cache::put(self::LAST_GOOD_QUAKES_CACHE_KEY, $earthquakes, now()->addHours(2));
        } else {
            $lastGoodQuakes = Cache::get(self::LAST_GOOD_QUAKES_CACHE_KEY);
            if (is_array($lastGoodQuakes) && ($lastGoodQuakes['available'] ?? false)) {
                $earthquakes = $lastGoodQuakes;
            }
        }

        $suspensionNews = $this->aggregateSuspensionSources(
            $responses,
            count(array_slice($socialRssUrls, 0, 3)),
            $fbPageId !== '' && $fbToken !== '',
            dryRun: $dryRun,
        );
        $taalVolcano = $this->parseTaalVolcanoFeed($responses['taal_volcano'] ?? null);
        $holidayItems = ($this->holidayProvider ?? app(PhilippineHolidayProvider::class))
            ->upcomingOrActiveHolidays($referenceDate);
        $holidays = [
            'available' => (bool) config('civic_safety.holidays_enabled', true),
            'detected' => $holidayItems !== [],
            'items' => $holidayItems,
            'latest' => $holidayItems[0] ?? null,
        ];
        $suggestedAlerts = $this->buildSuggestedAlerts($weather, $airQuality, $earthquakes, $suspensionNews, $taalVolcano, $holidays);
        $retractionUpdates = $suspensionNews['retraction_updates'] ?? [];
        $overallLevel = $this->computeOverallLevel($weather, $airQuality, $earthquakes, $suspensionNews, $taalVolcano, $holidays);

        $monitoredSources = [
            'Open-Meteo / wttr.in Weather',
            'Open-Meteo Taal Vog AQ',
            'PHIVOLCS / Taal Volcano Feed',
            'USGS Earthquake Feed',
            'Google News PH (Calamba/Laguna/Gov. Sol Aragones)',
            'Bing News PH (#WalangPasok)',
            'PH & Calamba Holiday Calendar (Nager.Date + LGU)',
        ];
        if (($this->aiClassifier ?? app(WalangPasokAiClassifier::class))->isConfigured()) {
            $monitoredSources[] = 'NVIDIA Nemotron 3.5 Lightning AI Verifier';
        }
        if ($socialRssUrls !== []) {
            $monitoredSources[] = 'Connected Social / FB RSS ('.count($socialRssUrls).')';
        }
        if ($fbPageId !== '' && $fbToken !== '') {
            $monitoredSources[] = 'Official Facebook Page Graph API';
        }

        return [
            'live' => $weather['available'] || $airQuality['available'] || $earthquakes['available'],
            'auto_publish_enabled' => (bool) config('civic_safety.auto_publish', true),
            'ai_verified_enabled' => ($this->aiClassifier ?? app(WalangPasokAiClassifier::class))->isConfigured(),
            'monitored_sources' => $monitoredSources,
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
            'taal_volcano' => $taalVolcano,
            'holidays' => $holidays,
            'suspension_news' => $suspensionNews,
            'ai_decisions' => $suspensionNews['ai_decisions'] ?? [],
            'retraction_updates' => $retractionUpdates,
            'suggested_alerts' => $suggestedAlerts,
        ];
    }

    /**
     * Combine multi-source social & news feeds (Google News, LGU search, Bing News, custom Facebook/Social RSS, Facebook Graph API).
     *
     * @param  array<string, mixed>  $responses
     * @return array<string, mixed>
     */
    private function aggregateSuspensionSources(
        array $responses,
        int $socialRssCount,
        bool $hasFacebookGraph,
        bool $dryRun = false,
    ): array {
        $items = [];
        $anyAvailable = false;
        $seenTitles = [];
        $classifier = $this->aiClassifier ?? app(WalangPasokAiClassifier::class);
        $aiEnabled = $classifier->isConfigured();

        $rssFeeds = [
            ['key' => 'news_google', 'label' => 'Google News PH', 'require_local' => true],
            ['key' => 'news_lgu', 'label' => 'Calamba LGU / DepEd Feed', 'require_local' => true],
            ['key' => 'news_holiday', 'label' => 'PH / Calamba Holiday News', 'require_local' => true],
            ['key' => 'news_bing', 'label' => 'Bing News PH', 'require_local' => true],
        ];
        for ($i = 0; $i < $socialRssCount; $i++) {
            $rssFeeds[] = ['key' => "social_rss_{$i}", 'label' => 'Social / Facebook Feed', 'require_local' => false];
        }

        foreach ($rssFeeds as $feed) {
            $parsed = $this->parseRssFeed($responses[$feed['key']] ?? null, $feed['label'], $feed['require_local'], includeAiKeywords: $aiEnabled);
            if ($parsed['available']) {
                $anyAvailable = true;
            }
            foreach ($parsed['items'] as $item) {
                $norm = strtolower(preg_replace('/\s+/', ' ', $item['title']) ?? $item['title']);
                if (isset($seenTitles[$norm])) {
                    continue;
                }
                $seenTitles[$norm] = true;
                $item['source_key'] = $feed['key'];
                $items[] = $item;
            }
        }

        if ($hasFacebookGraph) {
            $fbParsed = $this->parseFacebookGraphPosts($responses['facebook_page'] ?? null);
            if ($fbParsed['available']) {
                $anyAvailable = true;
            }
            foreach ($fbParsed['items'] as $item) {
                $item['source_key'] = 'facebook_page';
                $items[] = $item;
            }
        }

        usort($items, static fn (array $a, array $b): int => strcmp((string) ($b['published_at'] ?? ''), (string) ($a['published_at'] ?? '')));
        $items = array_slice($items, 0, 5);

        $aiDecisions = [];
        $retractionUpdates = [];

        if ($aiEnabled && $items !== []) {
            $verifiedItems = [];
            foreach ($items as $item) {
                $classified = $classifier->classifyCandidate($item, dryRun: $dryRun);
                $analysis = $classified['analysis'];
                $result = $classified['result'];

                $aiDecisions[] = [
                    'source_key' => $item['source_key'],
                    'title' => $item['title'],
                    'status' => $result['status'] ?? 'error',
                    'applies_to_kayanlog' => (bool) ($result['applies_to_kayanlog'] ?? false),
                    'effective_date' => $result['effective_date'] ?? null,
                    'levels_scope' => $result['levels_scope'] ?? null,
                    'cached' => $classified['cached'],
                    'edited' => $classified['edited'],
                    'rate_limited' => $classified['rate_limited'],
                    'error' => $classified['error'],
                ];

                if ($result === null) {
                    // On transient NVIDIA rate limit / timeout, fall back cleanly only if strict suspension keywords match
                    if ($this->matchesSuspensionKeywords(strtolower($item['title'].' '.($item['excerpt'] ?? '')))) {
                        $verifiedItems[] = $item;
                    }

                    continue;
                }

                if ($result['status'] === CivicFeedAnalysis::STATUS_LIFTED) {
                    if ($analysis !== null && $analysis->barangay_advisory_id !== null) {
                        $retractionUpdates[] = [
                            'advisory_id' => $analysis->barangay_advisory_id,
                            'analysis_id' => $analysis->id,
                            'title' => $item['title'],
                            'reason' => $result['reason'] ?: 'Official announcement indicates classes have resumed or suspension was lifted.',
                            'source_url' => $item['url'] ?? null,
                        ];
                    }

                    continue;
                }

                if (($result['applies_to_kayanlog'] ?? false) === true && in_array($result['status'], [
                    CivicFeedAnalysis::STATUS_ALL_CLASSES_SUSPENDED,
                    CivicFeedAnalysis::STATUS_F2F_SUSPENDED,
                    CivicFeedAnalysis::STATUS_HOLIDAY,
                ], true)) {
                    $item['ai_status'] = $result['status'];
                    $item['ai_effective_date'] = $result['effective_date'] ?? null;
                    $item['ai_levels_scope'] = $result['levels_scope'] ?? null;
                    $item['ai_reason'] = $result['reason'] ?? null;
                    $item['ai_location_covered'] = $result['location_covered'] ?? null;
                    $item['ai_analysis_id'] = $analysis?->id;
                    $item['ai_existing_advisory_id'] = $analysis?->barangay_advisory_id;
                    $item['ai_edited'] = $classified['edited'];
                    $verifiedItems[] = $item;
                }
            }

            $items = $verifiedItems;
        }

        return [
            'available' => $anyAvailable,
            'detected' => count($items) > 0,
            'items' => $items,
            'ai_decisions' => $aiDecisions,
            'retraction_updates' => $retractionUpdates,
        ];
    }

    /** @return array{available: bool, items: list<array<string, mixed>>} */
    private function parseRssFeed(mixed $response, string $defaultSource, bool $requireLocalKeyword, bool $includeAiKeywords = false): array
    {
        if (! $response instanceof Response || ! $response->successful()) {
            return ['available' => false, 'items' => []];
        }

        $body = $response->body();
        if (trim($body) === '') {
            return ['available' => false, 'items' => []];
        }

        $previous = libxml_use_internal_errors(true);
        $xml = simplexml_load_string($body);
        libxml_clear_errors();
        libxml_use_internal_errors($previous);

        if ($xml === false) {
            return ['available' => false, 'items' => []];
        }

        $nodes = isset($xml->channel->item) ? $xml->channel->item : ($xml->entry ?? []);
        $items = [];

        foreach ($nodes as $node) {
            $rawTitle = trim(html_entity_decode(strip_tags((string) $node->title), ENT_QUOTES | ENT_HTML5, 'UTF-8'));
            $rawDesc = trim(html_entity_decode(strip_tags((string) ($node->description ?? $node->summary ?? '')), ENT_QUOTES | ENT_HTML5, 'UTF-8'));
            $link = trim((string) ($node->link['href'] ?? $node->link ?? ''));
            $source = trim((string) ($node->source ?? '')) ?: $defaultSource;
            $pubDateRaw = trim((string) ($node->pubDate ?? $node->published ?? $node->updated ?? ''));

            if ($rawTitle === '') {
                continue;
            }

            $haystack = strtolower($rawTitle.' '.$rawDesc);
            $matchesCandidate = $this->matchesSuspensionKeywords($haystack)
                || ($includeAiKeywords && $this->matchesHolidayOrRetractionKeywords($haystack));
            if (! $matchesCandidate) {
                continue;
            }
            if ($requireLocalKeyword && ! $this->matchesLocalAreaKeywords($haystack)) {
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

            if ($publishedAt !== null && $publishedAt->lessThan(now('Asia/Manila')->subHours(36))) {
                continue;
            }

            $items[] = [
                'title' => $rawTitle,
                'excerpt' => $rawDesc !== '' ? mb_substr($rawDesc, 0, 220) : null,
                'source' => $source,
                'url' => str_starts_with($link, 'https://') ? $link : null,
                'published_at' => $publishedAt?->toIso8601String(),
                'published_human' => $publishedAt?->diffForHumans() ?? 'Recent',
            ];

            if (count($items) >= 3) {
                break;
            }
        }

        return ['available' => true, 'items' => $items];
    }

    /** @return array{available: bool, items: list<array<string, mixed>>} */
    private function parseFacebookGraphPosts(mixed $response): array
    {
        if (! $response instanceof Response || ! $response->successful()) {
            return ['available' => false, 'items' => []];
        }

        $posts = $response->json('data');
        if (! is_array($posts)) {
            return ['available' => false, 'items' => []];
        }

        $items = [];
        foreach ($posts as $post) {
            if (! is_array($post)) {
                continue;
            }
            $message = trim((string) ($post['message'] ?? ''));
            if ($message === '' || ! $this->matchesSuspensionKeywords(strtolower($message))) {
                continue;
            }

            $createdAt = null;
            if (is_string($post['created_time'] ?? null)) {
                try {
                    $createdAt = Carbon::parse($post['created_time'])->timezone('Asia/Manila');
                } catch (Throwable) {
                    $createdAt = null;
                }
            }

            if ($createdAt !== null && $createdAt->lessThan(now('Asia/Manila')->subHours(36))) {
                continue;
            }

            $firstLine = trim(strtok($message, "\r\n") ?: $message);
            $permalink = is_string($post['permalink_url'] ?? null) && str_starts_with($post['permalink_url'], 'https://')
                ? $post['permalink_url']
                : null;

            $items[] = [
                'title' => mb_substr($firstLine, 0, 140),
                'excerpt' => mb_substr($message, 0, 260),
                'source' => 'Official Facebook Page',
                'url' => $permalink,
                'published_at' => $createdAt?->toIso8601String(),
                'published_human' => $createdAt?->diffForHumans() ?? 'Recent',
            ];
        }

        return ['available' => true, 'items' => $items];
    }

    private function matchesSuspensionKeywords(string $lowerText): bool
    {
        foreach ([
            'walang pasok',
            '#walangpasok',
            'class suspension',
            'class suspensions',
            'suspension of classes',
            'suspends classes',
            'suspends face-to-face',
            'classes are suspended',
            'classes suspended',
            'suspendido ang klase',
            'suspensyon ng klase',
            'no classes',
            'shift to modular',
            'shift to asynchronous',
            'alternative delivery mode',
        ] as $keyword) {
            if (str_contains($lowerText, $keyword)) {
                return true;
            }
        }

        return false;
    }

    private function matchesHolidayOrRetractionKeywords(string $lowerText): bool
    {
        foreach ([
            'special non-working',
            'non-working holiday',
            'regular holiday',
            'proclamation no',
            'may pasok',
            'classes resume',
            'suspension lifted',
            'lifted class suspension',
            'no class suspension',
        ] as $keyword) {
            if (str_contains($lowerText, $keyword)) {
                return true;
            }
        }

        return false;
    }

    private function matchesLocalAreaKeywords(string $lowerText): bool
    {
        foreach ([
            'calamba',
            'kay-anlog',
            'kayanlog',
            'laguna',
            'sol aragones',
            'ross rizal',
            'calabarzon',
            'region iv-a',
            'all areas in luzon',
            'nationwide',
        ] as $place) {
            if (str_contains($lowerText, $place)) {
                return true;
            }
        }

        return false;
    }

    /**
     * Detect real Taal Volcano eruptions, ashfall, or Alert Level 2–5 escalations from PHIVOLCS / PH news RSS
     * while ignoring routine "remains at Alert Level 1" daily bulletins so residents are never spammed.
     *
     * @return array{available: bool, detected: bool, level: string, items: list<array<string, mixed>>, latest: ?array<string, mixed>}
     */
    private function parseTaalVolcanoFeed(mixed $response): array
    {
        if (! $response instanceof Response || ! $response->successful()) {
            return ['available' => false, 'detected' => false, 'level' => 'ok', 'items' => [], 'latest' => null];
        }

        $body = $response->body();
        if (trim($body) === '') {
            return ['available' => false, 'detected' => false, 'level' => 'ok', 'items' => [], 'latest' => null];
        }

        $previous = libxml_use_internal_errors(true);
        $xml = simplexml_load_string($body);
        libxml_clear_errors();
        libxml_use_internal_errors($previous);

        if ($xml === false) {
            return ['available' => false, 'detected' => false, 'level' => 'ok', 'items' => [], 'latest' => null];
        }

        $nodes = isset($xml->channel->item) ? $xml->channel->item : ($xml->entry ?? []);
        $items = [];
        $highestLevel = 'ok';

        foreach ($nodes as $node) {
            $rawTitle = trim(html_entity_decode(strip_tags((string) $node->title), ENT_QUOTES | ENT_HTML5, 'UTF-8'));
            $rawDesc = trim(html_entity_decode(strip_tags((string) ($node->description ?? $node->summary ?? '')), ENT_QUOTES | ENT_HTML5, 'UTF-8'));
            $link = trim((string) ($node->link['href'] ?? $node->link ?? ''));
            $source = trim((string) ($node->source ?? '')) ?: 'PHIVOLCS / News PH';
            $pubDateRaw = trim((string) ($node->pubDate ?? $node->published ?? $node->updated ?? ''));

            if ($rawTitle === '') {
                continue;
            }

            $haystack = strtolower($rawTitle.' '.$rawDesc);
            if (! str_contains($haystack, 'taal')) {
                continue;
            }

            $severity = $this->classifyTaalVolcanoSeverity($haystack);
            if ($severity === null) {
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

            if ($publishedAt !== null && $publishedAt->lessThan(now('Asia/Manila')->subHours(24))) {
                continue;
            }

            $highestLevel = $this->maxLevel($highestLevel, $severity);
            $items[] = [
                'title' => $rawTitle,
                'excerpt' => $rawDesc !== '' ? mb_substr($rawDesc, 0, 240) : null,
                'severity' => $severity,
                'source' => $source,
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
            'detected' => $items !== [],
            'level' => $highestLevel,
            'items' => $items,
            'latest' => $items[0] ?? null,
        ];
    }

    private function classifyTaalVolcanoSeverity(string $lowerText): ?string
    {
        $dangerSignals = [
            'alert level 3',
            'alert level 4',
            'alert level 5',
            'magmatic eruption',
            'phreatomagmatic eruption',
            'explosive eruption',
            'hazardous eruption',
            'taal erupts',
            'taal volcano erupts',
            'pumutok ang taal',
            'pumutok ang bulkang taal',
            'pagsabog ng taal',
            'heavy ashfall',
            'ashfall in laguna',
            'ashfall in calamba',
            'forced evacuation',
        ];
        foreach ($dangerSignals as $signal) {
            if (str_contains($lowerText, $signal)) {
                return 'danger';
            }
        }

        $warningSignals = [
            'alert level 2',
            'phreatic eruption',
            'minor eruption',
            'steam-driven eruption',
            'ash emission',
            'ashfall',
            'taal vog',
            'volcanic smog',
        ];
        foreach ($warningSignals as $signal) {
            if (str_contains($lowerText, $signal)) {
                return 'warning';
            }
        }

        // Ignore routine "remains at Alert Level 1" / "low-level unrest" bulletins.
        return null;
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

    /**
     * @param  array<string, mixed>  $weather
     * @param  array<string, mixed>  $airQuality
     * @param  array<string, mixed>  $earthquakes
     * @param  array<string, mixed>  $suspensionNews
     * @param  array<string, mixed>  $taalVolcano
     * @return list<array<string, mixed>>
     */
    private function buildSuggestedAlerts(
        array $weather,
        array $airQuality,
        array $earthquakes,
        array $suspensionNews,
        array $taalVolcano = [],
        array $holidays = [],
    ): array {
        $suggestions = [];

        if (($taalVolcano['detected'] ?? false) === true && is_array($taalVolcano['latest'] ?? null)) {
            $event = $taalVolcano['latest'];
            $severity = (string) ($event['severity'] ?? $taalVolcano['level'] ?? 'warning');
            $isDanger = $severity === 'danger';
            $excerpt = is_string($event['excerpt'] ?? null) && $event['excerpt'] !== ''
                ? " {$event['excerpt']}"
                : '';

            $suggestions[] = [
                'key' => 'taal_eruption',
                'fingerprint_seed' => (string) ($event['url'] ?? $event['title']),
                'title' => $isDanger
                    ? 'URGENT: Taal Volcano Eruption / Ashfall Alert — Brgy. Kay-Anlog'
                    : 'Taal Volcano Activity / Ashfall Advisory — Brgy. Kay-Anlog',
                'category' => 'taal_vog',
                'severity' => $severity,
                'affected_scope' => 'All Households & Schools · Brgy. Kay-Anlog, Calamba City',
                'source_label' => 'Auto-Detected · PHIVOLCS / '.(string) ($event['source'] ?? 'Taal Feed'),
                'source_url' => is_string($event['url'] ?? null) ? $event['url'] : null,
                'duration_hours' => $isDanger ? 24 : 18,
                'message' => sprintf(
                    'Taal Volcano alert detected: "%s".%s Close windows and doors, protect water containers, prepare N95 masks against ashfall/vog, and await official Calamba CDRRMO / Barangay Kay-Anlog evacuation or safety instructions.',
                    $event['title'],
                    $excerpt,
                ),
                'trigger_reason' => 'Auto-detected from PHIVOLCS / Taal Volcano eruption & ashfall monitoring feed.',
            ];
        }

        if (($suspensionNews['detected'] ?? false) === true && ! empty($suspensionNews['items'][0])) {
            $first = $suspensionNews['items'][0];
            $excerpt = is_string($first['excerpt'] ?? null) && $first['excerpt'] !== ''
                ? " {$first['excerpt']}"
                : '';
            $aiStatus = (string) ($first['ai_status'] ?? '');
            $aiLevels = trim((string) ($first['ai_levels_scope'] ?? ''));
            $aiDate = trim((string) ($first['ai_effective_date'] ?? ''));
            $aiReason = trim((string) ($first['ai_reason'] ?? ''));
            $dateSuffix = $aiDate !== '' ? " ({$aiDate})" : '';

            if ($aiStatus === CivicFeedAnalysis::STATUS_F2F_SUSPENDED) {
                $title = "NO FACE-TO-FACE CLASSES{$dateSuffix}: Shift to Online / Modular Learning";
                $severity = 'warning';
                $scope = ($aiLevels !== '' ? $aiLevels : 'Affected Levels (In-Person Only)').' · Calamba City / Brgy. Kay-Anlog';
                $message = sprintf(
                    'AI-verified advisory: Face-to-face classes are suspended (shift to online/modular learning) — "%s".%s %s',
                    $first['title'],
                    $aiReason !== '' ? " {$aiReason}" : $excerpt,
                    'Online or asynchronous classes may continue; check your school portal for instructions.',
                );
            } elseif ($aiStatus === CivicFeedAnalysis::STATUS_HOLIDAY) {
                $title = "WALANG PASOK (HOLIDAY){$dateSuffix}: Official Non-Working Holiday";
                $severity = 'warning';
                $scope = ($aiLevels !== '' ? $aiLevels : 'All Levels & Public Offices').' · Calamba City / Brgy. Kay-Anlog';
                $message = sprintf(
                    'AI-verified holiday proclamation: "%s".%s Classes and regular local government office operations are suspended.',
                    $first['title'],
                    $aiReason !== '' ? " {$aiReason}" : $excerpt,
                );
            } else {
                $title = $aiStatus === CivicFeedAnalysis::STATUS_ALL_CLASSES_SUSPENDED
                    ? "WALANG PASOK{$dateSuffix}: All Classes Suspended (Calamba / Laguna)"
                    : 'WALANG PASOK: Calamba / Laguna Class Suspension Alert';
                $severity = 'danger';
                $scope = ($aiLevels !== '' ? $aiLevels : 'All Affected Levels').' · Calamba City / Brgy. Kay-Anlog';
                $message = sprintf(
                    'Auto-detected local class suspension post: "%s".%s Parents and students in Barangay Kay-Anlog are advised to check school notices before commuting.',
                    $first['title'],
                    $aiReason !== '' ? " {$aiReason}" : $excerpt,
                );
            }

            $suggestions[] = [
                'key' => 'news_suspension',
                'fingerprint_seed' => (string) ($first['url'] ?? $first['title']),
                'title' => $title,
                'category' => 'class_suspension',
                'severity' => $severity,
                'affected_scope' => $scope,
                'source_label' => ($aiStatus !== '' ? 'AI-Verified · ' : 'Auto-Detected · ').(string) ($first['source'] ?? 'Social / News Feed'),
                'source_url' => is_string($first['url'] ?? null) ? $first['url'] : null,
                'duration_hours' => 18,
                'message' => $message,
                'trigger_reason' => $aiStatus !== ''
                    ? 'Verified by NVIDIA Nemotron 3.5 Lightning from Calamba / Laguna feeds.'
                    : 'Auto-detected from Calamba / Laguna social & news feeds.',
                'analysis_id' => $first['ai_analysis_id'] ?? null,
                'existing_advisory_id' => $first['ai_existing_advisory_id'] ?? null,
                'is_edited_update' => (bool) ($first['ai_edited'] ?? false),
            ];
        }

        if (($holidays['detected'] ?? false) === true && is_array($holidays['latest'] ?? null)) {
            $holiday = $holidays['latest'];
            $timingPrefix = ($holiday['is_today'] ?? false) ? 'TODAY' : 'UPCOMING';
            $suggestions[] = [
                'key' => 'holiday_calendar',
                'fingerprint_seed' => 'holiday:'.(string) ($holiday['date'] ?? '').':'.(string) ($holiday['name'] ?? ''),
                'title' => sprintf(
                    'WALANG PASOK (%s HOLIDAY): %s',
                    $timingPrefix,
                    (string) ($holiday['name'] ?? 'Public Holiday'),
                ),
                'category' => 'class_suspension',
                'severity' => 'warning',
                'affected_scope' => (string) ($holiday['scope'] ?? 'All Levels & Public Offices · Brgy. Kay-Anlog'),
                'source_label' => 'Auto-Detected · '.(string) ($holiday['source_label'] ?? 'PH Holiday Calendar'),
                'source_url' => null,
                'duration_hours' => 24,
                'message' => sprintf(
                    '%s (%s): %s',
                    (string) ($holiday['name'] ?? 'Official Holiday'),
                    (string) ($holiday['date_label'] ?? ''),
                    (string) ($holiday['note'] ?? 'Official non-working holiday — no classes.'),
                ),
                'trigger_reason' => 'Matched official Philippine / Calamba City holiday calendar.',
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
                    'source_label' => 'Auto-Detected · PAGASA Heat Index Threshold',
                    'source_url' => null,
                    'duration_hours' => 18,
                    'message' => sprintf(
                        'Heat index in Barangay Kay-Anlog is forecast to reach %.1f°C (PAGASA Danger level). Watch for school shift-to-modular announcements, stay hydrated, and limit midday outdoor exposure.',
                        $peakHeat,
                    ),
                    'trigger_reason' => sprintf('Peak heat index %.1f°C reached PAGASA Danger threshold (≥42°C).', $peakHeat),
                ];
            }

            if ($rainMm >= 15.0 || $gusts >= 62.0) {
                $suggestions[] = [
                    'key' => 'heavy_rain',
                    'title' => 'Heavy Rainfall & Wind Advisory in Barangay Kay-Anlog',
                    'category' => 'weather',
                    'severity' => 'danger',
                    'affected_scope' => 'Low-lying Puroks & Commuters · Brgy. Kay-Anlog',
                    'source_label' => 'Auto-Detected · Live Weather Sensor',
                    'source_url' => null,
                    'duration_hours' => 12,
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
                'source_label' => 'Auto-Detected · Open-Meteo Air Quality Monitor',
                'source_url' => null,
                'duration_hours' => 12,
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
                'fingerprint_seed' => (string) ($eq['url'] ?? ($eq['place'].':'.$eq['occurred_at'])),
                'title' => sprintf('Earthquake Safety Check — M%.1f Detected Nearby', (float) $eq['magnitude']),
                'category' => 'earthquake',
                'severity' => (string) $earthquakes['level'],
                'affected_scope' => 'All Households & Schools · Brgy. Kay-Anlog',
                'source_label' => 'Auto-Detected · USGS Seismic Feed',
                'source_url' => is_string($eq['url'] ?? null) ? $eq['url'] : null,
                'duration_hours' => 12,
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
     * @param  array<string, mixed>  $taalVolcano
     */
    private function computeOverallLevel(
        array $weather,
        array $airQuality,
        array $earthquakes,
        array $suspensionNews,
        array $taalVolcano = [],
        array $holidays = [],
    ): string {
        $level = 'ok';
        $level = $this->maxLevel($level, (string) ($weather['level'] ?? 'ok'));
        $level = $this->maxLevel($level, (string) ($airQuality['level'] ?? 'ok'));
        $level = $this->maxLevel($level, (string) ($earthquakes['level'] ?? 'ok'));
        $level = $this->maxLevel($level, (string) ($taalVolcano['level'] ?? 'ok'));

        if (($suspensionNews['detected'] ?? false) === true || ($holidays['detected'] ?? false) === true) {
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
            'auto_publish_enabled' => (bool) config('civic_safety.auto_publish', true),
            'monitored_sources' => [
                'Open-Meteo / wttr.in Weather',
                'Open-Meteo Taal Vog AQ',
                'PHIVOLCS / Taal Volcano Feed',
                'USGS Earthquake Feed',
                'Google News PH (Calamba/Laguna/Gov. Sol Aragones)',
                'Bing News PH (#WalangPasok)',
            ],
            'location' => (string) config('civic_safety.location_label', 'Barangay Kay-Anlog, Calamba City'),
            'latitude' => (float) config('civic_safety.latitude', 14.178),
            'longitude' => (float) config('civic_safety.longitude', 121.148),
            'updated_at' => now('Asia/Manila')->toIso8601String(),
            'overall_level' => 'ok',
            'overall_label' => 'Normal Civic Conditions',
            'weather' => ['available' => false, 'level' => 'ok', 'summary' => 'Weather sensor idle.'],
            'air_quality' => ['available' => false, 'level' => 'ok', 'category' => 'Unavailable', 'summary' => 'Air quality sensor idle.'],
            'earthquakes' => ['available' => false, 'level' => 'ok', 'count' => 0, 'items' => [], 'latest' => null],
            'taal_volcano' => ['available' => false, 'detected' => false, 'level' => 'ok', 'items' => [], 'latest' => null],
            'holidays' => ['available' => false, 'detected' => false, 'items' => [], 'latest' => null],
            'suspension_news' => ['available' => false, 'detected' => false, 'items' => [], 'ai_decisions' => [], 'retraction_updates' => []],
            'ai_decisions' => [],
            'retraction_updates' => [],
            'suggested_alerts' => [],
        ];
    }
}
