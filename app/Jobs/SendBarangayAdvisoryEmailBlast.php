<?php

namespace App\Jobs;

use App\Mail\BarangayAdvisoryMail;
use App\Models\BarangayAdvisory;
use App\Models\User;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;
use Throwable;

class SendBarangayAdvisoryEmailBlast implements ShouldQueue
{
    use Queueable;

    public int $tries = 1;

    public function __construct(
        public int $advisoryId,
    ) {}

    public function handle(): void
    {
        $advisory = BarangayAdvisory::query()->find($this->advisoryId);
        if ($advisory === null || ! $advisory->is_active) {
            return;
        }

        $limit = max(1, (int) config('civic_safety.email_blast_limit', 500));
        $recipients = User::query()
            ->where('role', 'resident')
            ->whereNotNull('email')
            ->where('email', '!=', '')
            ->with('resident')
            ->orderBy('id')
            ->limit($limit)
            ->get();

        $publishedAt = ($advisory->published_at ?? $advisory->created_at ?? now())
            ->timezone('Asia/Manila')
            ->format('M j, Y · g:i A');
        $portalUrl = route('home');
        $sent = 0;
        $seenEmails = [];

        foreach ($recipients as $user) {
            $email = trim((string) $user->email);
            $normalizedEmail = strtolower($email);
            if ($email === '' || filter_var($email, FILTER_VALIDATE_EMAIL) === false || isset($seenEmails[$normalizedEmail])) {
                continue;
            }
            $seenEmails[$normalizedEmail] = true;

            $residentName = $user->resident?->full_name ?: ($user->name ?: 'Resident');

            try {
                Mail::to($email)->send(new BarangayAdvisoryMail(
                    residentName: $residentName,
                    title: $advisory->title,
                    categoryLabel: $advisory->categoryLabel(),
                    severity: $advisory->severity,
                    severityLabel: $advisory->severityLabel(),
                    bodyMessage: $advisory->message,
                    affectedScope: $advisory->affected_scope,
                    sourceLabel: $advisory->source_label,
                    publishedAt: $publishedAt,
                    portalUrl: $portalUrl,
                ));
                $sent++;
            } catch (Throwable $exception) {
                Log::warning('Barangay advisory email failed for recipient.', [
                    'advisory_id' => $advisory->id,
                    'user_id' => $user->id,
                    'exception' => $exception::class,
                ]);
            }
        }

        if ($sent > 0) {
            $advisory->forceFill(['emails_sent_count' => $sent])->saveQuietly();
        }
    }
}
