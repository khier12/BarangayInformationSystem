<?php

namespace App\Support;

use App\Models\CivicFeedAnalysis;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Throwable;

class WalangPasokAiClassifier
{
    public function isConfigured(): bool
    {
        return filled(config('services.nvidia.key')) && (bool) config('civic_safety.ai_classification_enabled', true);
    }

    public function modelName(): string
    {
        return trim((string) config('services.nvidia.text_model', 'nvidia/nemotron-3.5-lightning-30b-a3b'));
    }

    /**
     * Classify a news/social candidate using NVIDIA Nemotron 3.5 Lightning with SHA-256 hash caching.
     * Unchanged posts reuse the stored analysis without making any API call; edited posts re-run AI
     * and update the existing CivicFeedAnalysis record (preserving its linked BarangayAdvisory ID).
     *
     * @param  array{
     *     source_key?: string,
     *     source?: string,
     *     title: string,
     *     excerpt?: ?string,
     *     url?: ?string,
     *     published_at?: ?string,
     *     external_id?: ?string,
     * }  $candidate
     * @return array{
     *     analysis: ?CivicFeedAnalysis,
     *     result: ?array<string, mixed>,
     *     cached: bool,
     *     edited: bool,
     *     rate_limited: bool,
     *     error: ?string,
     * }
     */
    public function classifyCandidate(array $candidate, bool $dryRun = false): array
    {
        $sourceKey = mb_substr(trim((string) ($candidate['source_key'] ?? 'news_feed')), 0, 120);
        $title = trim((string) ($candidate['title'] ?? ''));
        $excerpt = trim((string) ($candidate['excerpt'] ?? ''));
        $url = is_string($candidate['url'] ?? null) && str_starts_with($candidate['url'], 'https://')
            ? mb_substr(trim($candidate['url']), 0, 500)
            : null;
        $sourceLabel = trim((string) ($candidate['source'] ?? 'Official News / LGU Feed'));

        if ($title === '') {
            return [
                'analysis' => null,
                'result' => null,
                'cached' => false,
                'edited' => false,
                'rate_limited' => false,
                'error' => 'Empty candidate title.',
            ];
        }

        $externalSeed = filled($candidate['external_id'] ?? null)
            ? trim((string) $candidate['external_id'])
            : ($url ?? mb_strtolower(preg_replace('/\s+/', ' ', $title) ?? $title));
        $externalId = hash('sha256', $externalSeed);
        $contentHash = hash('sha256', mb_strtolower($title.'|'.$excerpt));

        $existing = CivicFeedAnalysis::query()
            ->where('source_key', $sourceKey)
            ->where('external_id', $externalId)
            ->first();

        if ($existing !== null && $existing->content_hash === $contentHash) {
            return [
                'analysis' => $existing,
                'result' => $this->formatAnalysisResult($existing),
                'cached' => true,
                'edited' => false,
                'rate_limited' => false,
                'error' => null,
            ];
        }

        $isEdited = $existing !== null;

        if (! $this->isConfigured()) {
            return [
                'analysis' => $existing,
                'result' => null,
                'cached' => false,
                'edited' => $isEdited,
                'rate_limited' => false,
                'error' => 'NVIDIA_API_KEY is not configured.',
            ];
        }

        $aiCall = $this->callNemotron($title, $excerpt, $sourceLabel, $candidate['published_at'] ?? null);
        if ($aiCall['parsed'] === null) {
            return [
                'analysis' => $existing,
                'result' => null,
                'cached' => false,
                'edited' => $isEdited,
                'rate_limited' => $aiCall['rate_limited'],
                'error' => $aiCall['error'],
            ];
        }

        $parsed = $aiCall['parsed'];

        if ($dryRun) {
            $previewModel = $existing !== null ? $existing->replicate() : new CivicFeedAnalysis;
            $previewModel->fill([
                'source_key' => $sourceKey,
                'external_id' => $externalId,
                'content_hash' => $contentHash,
                'source_title' => mb_substr($title, 0, 255),
                'source_url' => $url,
                'status' => $parsed['status'],
                'applies_to_kayanlog' => $parsed['applies_to_kayanlog'],
                'effective_date' => $parsed['effective_date'],
                'levels_scope' => $parsed['levels_scope'],
                'reason' => $parsed['reason'],
                'ai_model' => $this->modelName(),
                'raw_result' => $parsed,
                'barangay_advisory_id' => $existing?->barangay_advisory_id,
                'analyzed_at' => now(),
            ]);

            return [
                'analysis' => $previewModel,
                'result' => $parsed,
                'cached' => false,
                'edited' => $isEdited,
                'rate_limited' => false,
                'error' => null,
            ];
        }

        $record = $existing ?? new CivicFeedAnalysis([
            'source_key' => $sourceKey,
            'external_id' => $externalId,
        ]);

        $record->fill([
            'content_hash' => $contentHash,
            'source_title' => mb_substr($title, 0, 255),
            'source_url' => $url,
            'status' => $parsed['status'],
            'applies_to_kayanlog' => $parsed['applies_to_kayanlog'],
            'effective_date' => $parsed['effective_date'],
            'levels_scope' => $parsed['levels_scope'],
            'reason' => $parsed['reason'],
            'ai_model' => $this->modelName(),
            'raw_result' => $parsed,
            'analyzed_at' => now(),
        ]);
        $record->save();

        return [
            'analysis' => $record,
            'result' => $parsed,
            'cached' => false,
            'edited' => $isEdited,
            'rate_limited' => false,
            'error' => null,
        ];
    }

    /**
     * Call NVIDIA Nemotron 3.5 Lightning to classify an announcement in strict JSON.
     *
     * @return array{parsed: ?array<string, mixed>, rate_limited: bool, error: ?string}
     */
    private function callNemotron(string $title, string $excerpt, string $sourceLabel, ?string $publishedAt): array
    {
        $apiKey = trim((string) config('services.nvidia.key', ''));
        $baseUrl = rtrim((string) config('services.nvidia.base_url', 'https://integrate.api.nvidia.com/v1'), '/');
        $model = $this->modelName();
        $todayManila = now('Asia/Manila')->toDateString();

        $systemPrompt = implode("\n", [
            'You are a strict Philippine LGU civic advisory classifier for Barangay Kay-Anlog, Calamba City, Province of Laguna, Region IV-A (CALABARZON), Philippines.',
            "Today's local date in Asia/Manila is {$todayManila}.",
            'Analyze the given post/headline and return ONLY a single valid JSON object (no markdown, no extra text) with exact keys:',
            '{',
            '  "status": "all_classes_suspended" | "f2f_suspended" | "holiday" | "lifted" | "not_applicable",',
            '  "applies_to_kayanlog": true | false,',
            '  "effective_date": "YYYY-MM-DD" or null,',
            '  "location_covered": string,',
            '  "levels_scope": string (e.g. "All Levels (Public & Private)", "Preschool to Senior High School", "All Levels & Public Offices"),',
            '  "reason": string (concise 1-sentence factual explanation in English)',
            '}',
            'STRICT RULES:',
            '1. Barangay Kay-Anlog is inside Calamba City, Laguna, CALABARZON, Philippines. Set applies_to_kayanlog=true ONLY if the announcement covers Barangay Kay-Anlog, Calamba City, Province of Laguna, CALABARZON / Region IV-A, or Nationwide Philippines.',
            '2. Set applies_to_kayanlog=false if the announcement ONLY covers other cities/provinces (e.g. Cavite, Batangas, San Pedro, Binan, Santa Rosa, Cabuyao, Los Banos, Metro Manila, Cebu) and does NOT include Calamba City or Laguna-wide.',
            '3. Distinguish "all_classes_suspended" (no classes at all, both in-person and online/modular) vs "f2f_suspended" (face-to-face/in-person classes suspended ONLY, shifting to online/modular/asynchronous learning).',
            '4. Use "holiday" for official Regular Holidays or Special Non-Working Days (national or Calamba/Laguna proclamation). NEVER mark a "Special Working Day" as holiday — use "not_applicable".',
            '5. Use "lifted" if the post says "May Pasok", "No class suspension", "Classes resume", "Classes push through", or retracts/cancels a previous suspension.',
            '6. Use "not_applicable" for rumors, clickbait, fake news warnings, weather forecasts without an official suspension/holiday, or unrelated posts.',
        ]);

        $userContent = implode("\n", array_filter([
            "Source: {$sourceLabel}",
            $publishedAt !== null ? "Published At: {$publishedAt}" : null,
            "Headline/Title: {$title}",
            $excerpt !== '' ? "Details: {$excerpt}" : null,
        ]));

        try {
            $response = Http::withToken($apiKey)
                ->acceptJson()
                ->asJson()
                ->connectTimeout(8)
                ->timeout(25)
                ->post("{$baseUrl}/chat/completions", [
                    'model' => $model,
                    'messages' => [
                        ['role' => 'system', 'content' => $systemPrompt],
                        ['role' => 'user', 'content' => $userContent],
                    ],
                    'temperature' => 0.1,
                    'max_tokens' => 450,
                    'chat_template_kwargs' => ['enable_thinking' => false],
                ]);
        } catch (Throwable $exception) {
            Log::warning('NVIDIA Nemotron Walang Pasok classifier request failed.', [
                'exception' => $exception::class,
                'message' => $exception->getMessage(),
            ]);

            return ['parsed' => null, 'rate_limited' => false, 'error' => 'Network error contacting NVIDIA NIM.'];
        }

        if ($response->status() === 429) {
            Log::warning('NVIDIA Nemotron Walang Pasok classifier hit rate limit (HTTP 429).');

            return ['parsed' => null, 'rate_limited' => true, 'error' => 'NVIDIA API rate limit reached (HTTP 429).'];
        }

        if (! $response->successful()) {
            Log::warning('NVIDIA Nemotron Walang Pasok classifier returned error status.', [
                'status' => $response->status(),
                'body' => mb_substr($response->body(), 0, 300),
            ]);

            return ['parsed' => null, 'rate_limited' => false, 'error' => 'NVIDIA API HTTP '.$response->status().'.'];
        }

        $rawText = trim((string) data_get($response->json(), 'choices.0.message.content', ''));
        $decoded = $this->extractJsonObject($rawText);

        if ($decoded === null) {
            Log::warning('NVIDIA Nemotron returned non-JSON classification response.', [
                'snippet' => mb_substr($rawText, 0, 250),
            ]);

            return ['parsed' => null, 'rate_limited' => false, 'error' => 'Invalid JSON returned by NVIDIA Nemotron.'];
        }

        return [
            'parsed' => $this->normalizeParsedResult($decoded),
            'rate_limited' => false,
            'error' => null,
        ];
    }

    /** @return ?array<string, mixed> */
    private function extractJsonObject(string $rawText): ?array
    {
        if ($rawText === '') {
            return null;
        }

        $cleaned = preg_replace('/^```(?:json)?\s*|\s*```$/i', '', trim($rawText)) ?? trim($rawText);
        $decoded = json_decode($cleaned, true);
        if (is_array($decoded)) {
            return $decoded;
        }

        if (preg_match('/\{.*\}/s', $cleaned, $matches) === 1) {
            $decoded = json_decode($matches[0], true);
            if (is_array($decoded)) {
                return $decoded;
            }
        }

        return null;
    }

    /**
     * @param  array<string, mixed>  $decoded
     * @return array<string, mixed>
     */
    private function normalizeParsedResult(array $decoded): array
    {
        $status = strtolower(trim((string) ($decoded['status'] ?? CivicFeedAnalysis::STATUS_NOT_APPLICABLE)));
        if (! in_array($status, CivicFeedAnalysis::VALID_STATUSES, true)) {
            $status = CivicFeedAnalysis::STATUS_NOT_APPLICABLE;
        }

        $effectiveDate = null;
        $rawDate = trim((string) ($decoded['effective_date'] ?? ''));
        if ($rawDate !== '' && preg_match('/^\d{4}-\d{2}-\d{2}$/', $rawDate) === 1) {
            try {
                $effectiveDate = Carbon::createFromFormat('Y-m-d', $rawDate, 'Asia/Manila')->toDateString();
            } catch (Throwable) {
                $effectiveDate = null;
            }
        }

        $locationCovered = mb_substr(trim((string) ($decoded['location_covered'] ?? 'Calamba City, Laguna')), 0, 140);
        $levelsScope = mb_substr(trim((string) ($decoded['levels_scope'] ?? 'All Levels (Public & Private)')), 0, 180);
        $reason = mb_substr(trim((string) ($decoded['reason'] ?? '')), 0, 600);

        return [
            'status' => $status,
            'applies_to_kayanlog' => filter_var($decoded['applies_to_kayanlog'] ?? false, FILTER_VALIDATE_BOOLEAN),
            'effective_date' => $effectiveDate,
            'location_covered' => $locationCovered !== '' ? $locationCovered : 'Calamba City, Laguna',
            'levels_scope' => $levelsScope !== '' ? $levelsScope : 'All Levels (Public & Private)',
            'reason' => $reason,
        ];
    }

    /** @return array<string, mixed> */
    private function formatAnalysisResult(CivicFeedAnalysis $analysis): array
    {
        return [
            'status' => $analysis->status,
            'applies_to_kayanlog' => $analysis->applies_to_kayanlog,
            'effective_date' => $analysis->effective_date?->toDateString(),
            'location_covered' => (string) data_get($analysis->raw_result, 'location_covered', 'Calamba City, Laguna'),
            'levels_scope' => (string) ($analysis->levels_scope ?? 'All Levels (Public & Private)'),
            'reason' => (string) ($analysis->reason ?? ''),
        ];
    }
}
