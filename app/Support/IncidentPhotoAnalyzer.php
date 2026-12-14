<?php

namespace App\Support;

use App\Models\IncidentReport;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Storage;
use RuntimeException;
use Throwable;

class IncidentPhotoAnalyzer
{
    private const MAX_DIMENSION = 1024;

    private const VALID_URGENCIES = ['low', 'moderate', 'high', 'critical'];

    public function isConfigured(): bool
    {
        return filled(config('services.nvidia.key'));
    }

    public function modelName(): string
    {
        return trim((string) config('services.nvidia.vision_model', 'nvidia/nemotron-3.5-super-vl-120b-a12b'));
    }

    public function canAnalyze(IncidentReport $report): bool
    {
        if (empty($report->evidence_path)) {
            return false;
        }

        if (! str_starts_with(strtolower((string) $report->evidence_mime), 'image/')) {
            return false;
        }

        return Storage::disk('local')->exists($report->evidence_path);
    }

    /**
     * Inspect an incident report's uploaded photo using NVIDIA Nemotron 3.5 Super VL 120B
     * and return a structured visual triage report for barangay responders.
     *
     * @return array{
     *     scene_summary: string,
     *     detected_category: string,
     *     detected_category_label: string,
     *     urgency_level: string,
     *     urgency_reason: string,
     *     recommended_team: string,
     *     recommended_team_label: string,
     *     photo_matches_report: bool,
     *     match_note: string,
     *     suggested_first_action: string,
     *     model: string,
     *     analyzed_at: string,
     * }
     */
    public function analyze(IncidentReport $report): array
    {
        $apiKey = trim((string) config('services.nvidia.key', ''));
        if ($apiKey === '') {
            throw new RuntimeException('NVIDIA_API_KEY is not configured yet.');
        }

        if (! $this->canAnalyze($report)) {
            throw new RuntimeException('This incident report does not have an analyzable image attachment.');
        }

        $dataUri = $this->encodeEvidenceAsDataUri($report);
        $baseUrl = rtrim((string) config('services.nvidia.base_url', 'https://integrate.api.nvidia.com/v1'), '/');
        $model = $this->modelName();

        $allowedCategories = implode(', ', array_keys(IncidentReport::CATEGORY_TEAMS));
        $allowedTeams = implode(', ', array_keys(IncidentReport::TEAM_LABELS));

        $instruction = implode("\n", [
            'You are an AI visual triage assistant for Barangay Kay-Anlog, Calamba City, Laguna (Philippines) helping barangay staff review an Online Sumbong incident photo.',
            'Carefully examine the attached photo and compare it with the resident report details below (written in English, Tagalog, or Taglish).',
            'Return ONLY a single valid JSON object (no markdown fences, no extra commentary) with exact keys:',
            '{',
            '  "scene_summary": "1-2 concise objective sentences describing what is visibly shown in the photo.",',
            "  \"detected_category\": one of [{$allowedCategories}],",
            '  "urgency_level": "low" | "moderate" | "high" | "critical",',
            '  "urgency_reason": "Short factual reason for the chosen urgency level.",',
            "  \"recommended_team\": one of [{$allowedTeams}],",
            '  "photo_matches_report": true | false,',
            '  "match_note": "Short 1-sentence note explaining whether the photo supports the resident description.",',
            '  "suggested_first_action": "Practical 1-sentence immediate action for Barangay Kay-Anlog staff or responders."',
            '}',
            'Team routing guide: tanod = noise, public disturbance, brawls, illegal parking/obstruction; maintenance = flooding, broken streetlight/wires, potholes, garbage/clogged drains, water leaks; leadership = domestic violence, weapons, suspicious crime/break-in; admin = general/non-emergency administrative concerns.',
            'Privacy rule: NEVER include personal names or speculate on identities of people in the photo.',
            '',
            'Resident report location: '.(string) $report->location,
            'Resident report description: '.(string) $report->description,
        ]);

        try {
            $response = Http::withToken($apiKey)
                ->acceptJson()
                ->asJson()
                ->connectTimeout(10)
                ->timeout(40)
                ->post("{$baseUrl}/chat/completions", [
                    'model' => $model,
                    'messages' => [
                        [
                            'role' => 'user',
                            'content' => [
                                ['type' => 'text', 'text' => $instruction],
                                ['type' => 'image_url', 'image_url' => ['url' => $dataUri]],
                            ],
                        ],
                    ],
                    'temperature' => 0.1,
                    'max_tokens' => 550,
                    'chat_template_kwargs' => ['enable_thinking' => false],
                ]);
        } catch (Throwable $exception) {
            Log::warning('NVIDIA incident photo analyzer request failed.', [
                'incident_id' => $report->id,
                'exception' => $exception::class,
                'message' => $exception->getMessage(),
            ]);

            throw new RuntimeException('Could not reach the NVIDIA Vision AI service right now. Please try again.');
        }

        if ($response->status() === 429) {
            throw new RuntimeException('NVIDIA Vision AI rate limit reached. Wait a few seconds and try again.');
        }

        if (! $response->successful()) {
            Log::warning('NVIDIA incident photo analyzer returned error status.', [
                'incident_id' => $report->id,
                'status' => $response->status(),
                'body' => mb_substr($response->body(), 0, 350),
            ]);

            throw new RuntimeException('NVIDIA Vision AI returned HTTP '.$response->status().'. Please try again.');
        }

        $rawText = trim((string) data_get($response->json(), 'choices.0.message.content', ''));
        $decoded = $this->extractJsonObject($rawText);
        if ($decoded === null) {
            Log::warning('NVIDIA incident photo analyzer returned non-JSON output.', [
                'incident_id' => $report->id,
                'snippet' => mb_substr($rawText, 0, 250),
            ]);

            throw new RuntimeException('NVIDIA Vision AI returned an unreadable response. Please try again.');
        }

        return $this->normalizeAnalysis($decoded, $report, $model);
    }

    /**
     * Run visual analysis, persist results onto the IncidentReport, and optionally refine
     * generic "other" auto-categorization when the photo clearly identifies the hazard.
     *
     * @return ?array<string, mixed>
     */
    public function analyzeAndPersist(IncidentReport $report, bool $refineRouting = false): ?array
    {
        if (! $this->isConfigured() || ! $this->canAnalyze($report)) {
            return null;
        }

        $analysis = $this->analyze($report);

        $updates = [
            'ai_analysis' => $analysis,
            'ai_analyzed_at' => now(),
        ];

        if (
            $refineRouting
            && $report->status === IncidentReport::STATUS_SUBMITTED
            && $report->category === 'other'
            && ($analysis['photo_matches_report'] ?? false) === true
            && $analysis['detected_category'] !== 'other'
        ) {
            $updates['category'] = $analysis['detected_category'];
            $updates['suggested_team'] = $analysis['recommended_team'];
        }

        $report->forceFill($updates)->save();

        return $analysis;
    }

    private function encodeEvidenceAsDataUri(IncidentReport $report): string
    {
        $raw = Storage::disk('local')->get((string) $report->evidence_path);
        if (! is_string($raw) || $raw === '') {
            throw new RuntimeException('Could not read the incident evidence image from storage.');
        }

        $mime = (string) ($report->evidence_mime ?: 'image/jpeg');
        $optimized = $this->downscaleToJpegIfNeeded($raw);
        if ($optimized !== null) {
            $raw = $optimized['binary'];
            $mime = $optimized['mime'];
        }

        return sprintf('data:%s;base64,%s', $mime, base64_encode($raw));
    }

    /** @return ?array{binary: string, mime: string} */
    private function downscaleToJpegIfNeeded(string $raw): ?array
    {
        if (! function_exists('imagecreatefromstring') || ! function_exists('imagejpeg')) {
            return null;
        }

        $info = @getimagesizefromstring($raw);
        if (! is_array($info) || ($info[0] ?? 0) <= 0 || ($info[1] ?? 0) <= 0) {
            return null;
        }

        $width = (int) $info[0];
        $height = (int) $info[1];
        $isJpegOrPng = in_array((int) ($info[2] ?? 0), [IMAGETYPE_JPEG, IMAGETYPE_PNG], true);

        if ($width <= self::MAX_DIMENSION && $height <= self::MAX_DIMENSION && $isJpegOrPng) {
            return null;
        }

        $source = @imagecreatefromstring($raw);
        if ($source === false) {
            return null;
        }

        $scale = min(1.0, self::MAX_DIMENSION / max($width, $height));
        $targetWidth = max(1, (int) round($width * $scale));
        $targetHeight = max(1, (int) round($height * $scale));

        $canvas = imagecreatetruecolor($targetWidth, $targetHeight);
        if ($canvas === false) {
            imagedestroy($source);

            return null;
        }

        $white = imagecolorallocate($canvas, 255, 255, 255);
        imagefill($canvas, 0, 0, $white);
        imagecopyresampled($canvas, $source, 0, 0, 0, 0, $targetWidth, $targetHeight, $width, $height);

        ob_start();
        imagejpeg($canvas, null, 86);
        $binary = ob_get_clean();

        imagedestroy($canvas);
        imagedestroy($source);

        if (! is_string($binary) || $binary === '') {
            return null;
        }

        return [
            'binary' => $binary,
            'mime' => 'image/jpeg',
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
     * @return array{
     *     scene_summary: string,
     *     detected_category: string,
     *     detected_category_label: string,
     *     urgency_level: string,
     *     urgency_reason: string,
     *     recommended_team: string,
     *     recommended_team_label: string,
     *     photo_matches_report: bool,
     *     match_note: string,
     *     suggested_first_action: string,
     *     model: string,
     *     analyzed_at: string,
     * }
     */
    private function normalizeAnalysis(array $decoded, IncidentReport $report, string $model): array
    {
        $category = strtolower(trim((string) ($decoded['detected_category'] ?? $report->category)));
        if (! array_key_exists($category, IncidentReport::CATEGORY_TEAMS)) {
            $category = array_key_exists($report->category, IncidentReport::CATEGORY_TEAMS) ? $report->category : 'other';
        }

        $team = strtolower(trim((string) ($decoded['recommended_team'] ?? IncidentReport::CATEGORY_TEAMS[$category][1])));
        if (! array_key_exists($team, IncidentReport::TEAM_LABELS)) {
            $team = IncidentReport::CATEGORY_TEAMS[$category][1];
        }

        $urgency = strtolower(trim((string) ($decoded['urgency_level'] ?? 'moderate')));
        if (! in_array($urgency, self::VALID_URGENCIES, true)) {
            $urgency = 'moderate';
        }

        $summary = mb_substr(trim((string) ($decoded['scene_summary'] ?? 'Uploaded incident photo reviewed by AI visual triage.')), 0, 500);
        $urgencyReason = mb_substr(trim((string) ($decoded['urgency_reason'] ?? 'Assessed based on visible scene conditions and report description.')), 0, 300);
        $matchNote = mb_substr(trim((string) ($decoded['match_note'] ?? 'Visual evidence compared against the submitted description.')), 0, 300);
        $firstAction = mb_substr(trim((string) ($decoded['suggested_first_action'] ?? 'Dispatch the assigned barangay response team to inspect the reported location.')), 0, 350);

        return [
            'scene_summary' => $summary !== '' ? $summary : 'Uploaded incident photo reviewed by AI visual triage.',
            'detected_category' => $category,
            'detected_category_label' => IncidentReport::CATEGORY_TEAMS[$category][0],
            'urgency_level' => $urgency,
            'urgency_reason' => $urgencyReason,
            'recommended_team' => $team,
            'recommended_team_label' => IncidentReport::TEAM_LABELS[$team],
            'photo_matches_report' => filter_var($decoded['photo_matches_report'] ?? true, FILTER_VALIDATE_BOOLEAN),
            'match_note' => $matchNote,
            'suggested_first_action' => $firstAction,
            'model' => $model,
            'analyzed_at' => now('Asia/Manila')->toIso8601String(),
        ];
    }
}
