<?php

namespace App\Support;

use App\Jobs\SendBarangayAdvisoryEmailBlast;
use App\Jobs\SendCivicAdvisoryPushBlast;
use App\Models\BarangayAdvisory;
use App\Models\CivicFeedAnalysis;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Throwable;

class CivicAdvisoryAutoPublisher
{
    /**
     * Automatically publish verified alerts from a CivicSafetyMonitor snapshot without admin intervention.
     * Deduplicated by SHA-256 fingerprint so archived or already-published events are never duplicated.
     *
     * @param  array<string, mixed>  $snapshot
     */
    public function syncFromSnapshot(array $snapshot, ?bool $sendEmails = null): int
    {
        if (! config('civic_safety.auto_publish', true)) {
            return 0;
        }

        $suggestions = $snapshot['suggested_alerts'] ?? [];
        $retractions = $snapshot['retraction_updates'] ?? [];
        if ((! is_array($suggestions) || $suggestions === []) && (! is_array($retractions) || $retractions === [])) {
            return 0;
        }

        $shouldEmail = $sendEmails ?? (bool) config('civic_safety.auto_email_blast', true);
        $publishedCount = 0;

        if (is_array($retractions)) {
            foreach ($retractions as $retraction) {
                if (! is_array($retraction) || empty($retraction['advisory_id'])) {
                    continue;
                }
                $advisory = BarangayAdvisory::query()->find((int) $retraction['advisory_id']);
                if ($advisory === null) {
                    continue;
                }
                $reason = trim((string) ($retraction['reason'] ?? 'Suspension lifted or classes resumed per official update.'));
                $advisory->update([
                    'title' => mb_substr('UPDATE — LIFTED / MAY PASOK: '.preg_replace('/^(WALANG PASOK|NO FACE-TO-FACE CLASSES|UPDATE — LIFTED \/ MAY PASOK)[^:]*:\s*/i', '', $advisory->title), 0, 160),
                    'severity' => BarangayAdvisory::SEVERITY_INFO,
                    'message' => mb_substr("UPDATE (Retraction / Correction): {$reason}", 0, 1500),
                    'is_active' => false,
                ]);
            }
        }

        if (! is_array($suggestions)) {
            return 0;
        }

        foreach ($suggestions as $suggestion) {
            if (! is_array($suggestion)) {
                continue;
            }

            $title = trim((string) ($suggestion['title'] ?? ''));
            $message = trim((string) ($suggestion['message'] ?? ''));
            if ($title === '' || $message === '') {
                continue;
            }

            // If an edited official post already has a linked advisory, update it in place instead of creating a duplicate
            if (! empty($suggestion['existing_advisory_id']) && ! empty($suggestion['is_edited_update'])) {
                $existingAdvisory = BarangayAdvisory::query()->find((int) $suggestion['existing_advisory_id']);
                if ($existingAdvisory !== null) {
                    $existingAdvisory->update([
                        'title' => mb_substr($title, 0, 160),
                        'severity' => in_array((string) ($suggestion['severity'] ?? ''), BarangayAdvisory::SEVERITIES, true)
                            ? (string) $suggestion['severity']
                            : $existingAdvisory->severity,
                        'message' => mb_substr($message, 0, 1500),
                        'affected_scope' => filled($suggestion['affected_scope'] ?? null)
                            ? mb_substr(trim((string) $suggestion['affected_scope']), 0, 160)
                            : $existingAdvisory->affected_scope,
                        'is_active' => true,
                    ]);

                    continue;
                }
            }

            $fingerprint = $this->fingerprintFor($suggestion);

            // Respect existing active OR staff-archived record with the same fingerprint
            $existingByFingerprint = BarangayAdvisory::query()->where('fingerprint', $fingerprint)->first();
            if ($existingByFingerprint !== null) {
                if (! empty($suggestion['analysis_id'])) {
                    CivicFeedAnalysis::query()
                        ->whereKey((int) $suggestion['analysis_id'])
                        ->whereNull('barangay_advisory_id')
                        ->update(['barangay_advisory_id' => $existingByFingerprint->id]);
                }

                continue;
            }

            $category = (string) ($suggestion['category'] ?? BarangayAdvisory::CATEGORY_GENERAL);
            if (! array_key_exists($category, BarangayAdvisory::CATEGORY_LABELS)) {
                $category = BarangayAdvisory::CATEGORY_GENERAL;
            }

            $severity = (string) ($suggestion['severity'] ?? BarangayAdvisory::SEVERITY_WARNING);
            if (! in_array($severity, BarangayAdvisory::SEVERITIES, true)) {
                $severity = BarangayAdvisory::SEVERITY_WARNING;
            }

            $durationHours = (int) ($suggestion['duration_hours'] ?? ($category === BarangayAdvisory::CATEGORY_CLASS_SUSPENSION ? 18 : 12));
            $durationHours = max(1, min(72, $durationHours));

            $sourceUrl = is_string($suggestion['source_url'] ?? null) && str_starts_with($suggestion['source_url'], 'https://')
                ? mb_substr($suggestion['source_url'], 0, 500)
                : null;

            try {
                DB::transaction(function () use ($title, $category, $severity, $message, $suggestion, $sourceUrl, $fingerprint, $durationHours, $shouldEmail): void {
                    $advisory = BarangayAdvisory::create([
                        'title' => mb_substr($title, 0, 160),
                        'category' => $category,
                        'severity' => $severity,
                        'message' => mb_substr($message, 0, 1500),
                        'affected_scope' => filled($suggestion['affected_scope'] ?? null)
                            ? mb_substr(trim((string) $suggestion['affected_scope']), 0, 160)
                            : 'Barangay Kay-Anlog, Calamba City',
                        'source_label' => filled($suggestion['source_label'] ?? null)
                            ? mb_substr(trim((string) $suggestion['source_label']), 0, 120)
                            : 'Automated Civic Safety Monitor',
                        'source_url' => $sourceUrl,
                        'is_active' => true,
                        'is_auto_suggested' => true,
                        'fingerprint' => $fingerprint,
                        'published_by' => null,
                        'published_at' => now(),
                        'expires_at' => now()->addHours($durationHours),
                    ]);

                    if (! empty($suggestion['analysis_id'])) {
                        CivicFeedAnalysis::query()
                            ->whereKey((int) $suggestion['analysis_id'])
                            ->update(['barangay_advisory_id' => $advisory->id]);
                    }

                    $queueConnection = app()->runningInConsole() ? 'sync' : 'deferred';

                    SendCivicAdvisoryPushBlast::dispatch($advisory->id)
                        ->onConnection($queueConnection)
                        ->afterCommit();

                    if ($shouldEmail) {
                        SendBarangayAdvisoryEmailBlast::dispatch($advisory->id)
                            ->onConnection($queueConnection)
                            ->afterCommit();
                    }
                });

                $publishedCount++;
            } catch (UniqueConstraintViolationException) {
                // Concurrent worker already published this exact alert — safely skip
            } catch (Throwable $exception) {
                Log::warning('Civic advisory auto-publish failed.', [
                    'fingerprint' => $fingerprint,
                    'exception' => $exception::class,
                ]);
            }
        }

        return $publishedCount;
    }

    /**
     * Simulate an incoming social/weather detection through the real auto-publishing pipeline (for live testing/demos).
     */
    public function simulateScenario(string $scenario, bool $sendEmailBlast = false): BarangayAdvisory
    {
        $nonce = now('Asia/Manila')->format('YmdHis').'-'.random_int(100, 999);

        $draft = match ($scenario) {
            'heat_danger' => [
                'key' => 'sim_heat_'.$nonce,
                'title' => 'AUTO-ALERT: Extreme Heat Index (43.5°C) — Shift to Modular Classes',
                'category' => BarangayAdvisory::CATEGORY_CLASS_SUSPENSION,
                'severity' => BarangayAdvisory::SEVERITY_DANGER,
                'affected_scope' => 'All Levels (Public & Private) · Brgy. Kay-Anlog / Calamba City',
                'source_label' => 'Auto-Detected · PAGASA Heat Index Sensor',
                'source_url' => null,
                'duration_hours' => 18,
                'message' => 'Automated live heat sensor detected 43.5°C (PAGASA Danger Level) in Barangay Kay-Anlog. Parents and students are advised to check DepEd/Calamba LGU modular class shift notices before traveling to school.',
            ],
            'taal_vog' => [
                'key' => 'sim_vog_'.$nonce,
                'title' => 'AUTO-ALERT: Taal Volcanic Smog (Vog) Detected in Calamba',
                'category' => BarangayAdvisory::CATEGORY_TAAL_VOG,
                'severity' => BarangayAdvisory::SEVERITY_WARNING,
                'affected_scope' => 'All Residents (Children, Seniors & Asthmatic) · Brgy. Kay-Anlog',
                'source_label' => 'Auto-Detected · Open-Meteo SO₂ / Air Quality Sensor',
                'source_url' => null,
                'duration_hours' => 18,
                'message' => 'Elevated sulfur dioxide (SO₂) and fine particulates (PM2.5) consistent with Taal Vog were detected automatically in Barangay Kay-Anlog. Close windows, limit outdoor exposure, and wear an N95 mask outdoors.',
            ],
            'taal_eruption' => [
                'key' => 'sim_taal_eruption_'.$nonce,
                'title' => 'URGENT: Taal Volcano Eruption / Ashfall Alert — Brgy. Kay-Anlog',
                'category' => BarangayAdvisory::CATEGORY_TAAL_VOG,
                'severity' => BarangayAdvisory::SEVERITY_DANGER,
                'affected_scope' => 'All Households & Schools · Brgy. Kay-Anlog, Calamba City',
                'source_label' => 'Auto-Detected · PHIVOLCS / Taal Volcano Feed',
                'source_url' => null,
                'duration_hours' => 24,
                'message' => 'PHIVOLCS raised Taal Volcano eruption / ashfall warning affecting Batangas & Laguna. Close windows and doors, cover water sources, prepare N95 masks, and await official Calamba CDRRMO / Barangay Kay-Anlog safety instructions.',
            ],
            'earthquake' => [
                'key' => 'sim_earthquake_'.$nonce,
                'title' => 'URGENT: Earthquake Safety Check — M5.4 Detected Nearby',
                'category' => BarangayAdvisory::CATEGORY_EARTHQUAKE,
                'severity' => BarangayAdvisory::SEVERITY_DANGER,
                'affected_scope' => 'All Households & Schools · Brgy. Kay-Anlog',
                'source_label' => 'Auto-Detected · USGS Seismic Feed',
                'source_url' => null,
                'duration_hours' => 12,
                'message' => 'A Magnitude 5.4 earthquake was detected near Batangas / Laguna. Drop, Cover, and Hold during aftershocks, inspect structures for cracks, and contact Barangay Tanod immediately for emergency assistance.',
            ],
            default => [
                'key' => 'sim_social_'.$nonce,
                'title' => 'WALANG PASOK: Calamba / Laguna Class Suspension Detected',
                'category' => BarangayAdvisory::CATEGORY_CLASS_SUSPENSION,
                'severity' => BarangayAdvisory::SEVERITY_DANGER,
                'affected_scope' => 'All Levels (Public & Private) · Calamba City / Brgy. Kay-Anlog',
                'source_label' => 'Auto-Detected · Calamba LGU / Social & News Feed',
                'source_url' => null,
                'duration_hours' => 18,
                'message' => 'Automatically detected official "#WalangPasok" class suspension announcement covering Calamba City / Laguna due to inclement weather. Parents and students in Barangay Kay-Anlog are alerted immediately — stay safe indoors.',
            ],
        };

        $this->syncFromSnapshot(['suggested_alerts' => [$draft]], sendEmails: $sendEmailBlast);

        return BarangayAdvisory::query()
            ->where('fingerprint', $this->fingerprintFor($draft))
            ->firstOrFail();
    }

    /** @param  array<string, mixed>  $suggestion */
    public function fingerprintFor(array $suggestion): string
    {
        $key = (string) ($suggestion['key'] ?? 'alert');
        $uniqueSeed = (string) ($suggestion['fingerprint_seed']
            ?? $suggestion['source_url']
            ?? ($key.':'.now('Asia/Manila')->toDateString()));

        return hash('sha256', "auto|{$key}|{$uniqueSeed}");
    }
}
