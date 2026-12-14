<?php

namespace App\Models;

use Database\Factories\IncidentReportFactory;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class IncidentReport extends Model
{
    /** @use HasFactory<IncidentReportFactory> */
    use HasFactory;

    public const STATUS_SUBMITTED = 'Submitted';

    public const STATUS_ASSIGNED = 'Assigned';

    public const STATUS_RESPONDING = 'Responding';

    public const STATUS_RESOLVED = 'Resolved';

    public const STATUS_CLOSED = 'Closed';

    public const ACTIVE_STATUSES = [
        self::STATUS_SUBMITTED,
        self::STATUS_ASSIGNED,
        self::STATUS_RESPONDING,
    ];

    public const CATEGORY_TEAMS = [
        'noise_complaint' => ['Noise Complaint', 'tanod'],
        'domestic_disturbance' => ['Domestic Disturbance', 'leadership'],
        'public_disturbance' => ['Public Disturbance', 'tanod'],
        'illegal_parking' => ['Illegal Parking / Road Obstruction', 'tanod'],
        'garbage_sanitation' => ['Garbage / Sanitation', 'maintenance'],
        'infrastructure' => ['Streetlight / Infrastructure', 'maintenance'],
        'suspicious_activity' => ['Suspicious Activity', 'leadership'],
        'other' => ['General Concern', 'admin'],
    ];

    /**
     * Bilingual (Tagalog, Taglish & English) keyword rules used to automatically
     * classify resident Online Sumbong reports and route them to the right barangay team.
     *
     * @var array<string, list<array{0: string, 1: int}>>
     */
    private const AUTO_CATEGORY_RULES = [
        'domestic_disturbance' => [
            ['domestic violence', 4],
            ['domestic disturbance', 4],
            ['away mag-asawa', 4],
            ['away pamilya', 4],
            ['binubugbog', 4],
            ['pananakit sa bata', 4],
            ['pananakit sa asawa', 4],
            ['child abuse', 4],
            ['family violence', 4],
            ['mag-asawa', 3],
            ['vawc', 4],
            ['bugbog', 3],
            ['sinasaktan', 3],
            ['asawa', 2],
            ['domestic', 3],
            ['abuse', 2],
        ],
        'suspicious_activity' => [
            ['akyat bahay', 4],
            ['akyat-bahay', 4],
            ['kahina-hinala', 4],
            ['suspicious activity', 4],
            ['break-in', 4],
            ['may dalang armas', 4],
            ['magnanakaw', 4],
            ['pagnanakaw', 4],
            ['holdap', 4],
            ['snatcher', 4],
            ['ninakaw', 3],
            ['nakaw', 3],
            ['thief', 3],
            ['robbery', 3],
            ['snatch', 3],
            ['trespass', 3],
            ['suspicious', 3],
            ['droga', 3],
            ['drugs', 3],
            ['shabu', 4],
            ['pusher', 3],
            ['stalker', 3],
            ['weapon', 3],
            ['baril', 3],
            ['kutsilyo', 3],
            ['patalim', 3],
            ['knife', 3],
            ['gun', 3],
            ['loitering', 2],
        ],
        'noise_complaint' => [
            ['loud music', 4],
            ['sound system', 4],
            ['sobrang ingay', 4],
            ['malakas na tugtog', 4],
            ['noise complaint', 4],
            ['videoke', 4],
            ['karaoke', 4],
            ['maingay', 3],
            ['ingay', 3],
            ['patugtog', 3],
            ['tambutso', 3],
            ['muffler', 3],
            ['speaker', 3],
            ['inuman', 2],
            ['sigawan', 2],
            ['noise', 3],
            ['loud', 2],
            ['music', 2],
            ['barking', 2],
        ],
        'illegal_parking' => [
            ['illegal parking', 4],
            ['road obstruction', 4],
            ['double parking', 4],
            ['blocked driveway', 4],
            ['blocking the road', 4],
            ['blocking sidewalk', 4],
            ['harang sa daan', 4],
            ['harang sa kalsada', 4],
            ['nakaparada', 4],
            ['nakaharang', 3],
            ['obstruction', 3],
            ['parking', 3],
            ['parked', 2],
            ['driveway', 2],
            ['harang', 2],
        ],
        'garbage_sanitation' => [
            ['baradong kanal', 4],
            ['barado ang kanal', 4],
            ['illegal dumping', 4],
            ['nagtatapon ng basura', 4],
            ['clogged drain', 4],
            ['patay na hayop', 4],
            ['dead animal', 4],
            ['basura', 4],
            ['garbage', 4],
            ['sanitation', 4],
            ['drainage', 3],
            ['sewage', 3],
            ['tambak', 3],
            ['mabaho', 3],
            ['masangsang', 3],
            ['kanal', 3],
            ['trash', 3],
            ['waste', 3],
            ['kalat', 2],
            ['stink', 2],
            ['clogged', 2],
            ['barado', 2],
        ],
        'infrastructure' => [
            ['poste ng ilaw', 4],
            ['pundidong ilaw', 4],
            ['ilaw sa poste', 4],
            ['busted light', 4],
            ['broken light', 4],
            ['walang ilaw', 4],
            ['sira ang kalsada', 4],
            ['sirang kalsada', 4],
            ['damaged road', 4],
            ['broken pipe', 4],
            ['tagas ng tubig', 4],
            ['water leak', 4],
            ['nakalaylay na kable', 4],
            ['live wire', 4],
            ['streetlight', 4],
            ['street light', 4],
            ['pundido', 4],
            ['pothole', 4],
            ['lubak', 3],
            ['poste', 3],
            ['kable', 3],
            ['kuryente', 3],
            ['tulay', 3],
            ['bridge', 3],
            ['sidewalk', 2],
            ['flooding', 3],
            ['baha', 3],
            ['flood', 3],
            ['leak', 2],
            ['pipe', 2],
            ['wire', 2],
            ['ilaw', 2],
        ],
        'public_disturbance' => [
            ['away sa kalsada', 4],
            ['away sa labas', 4],
            ['basag-ulo', 4],
            ['basag ulo', 4],
            ['public disturbance', 4],
            ['nag-aaway', 4],
            ['nagaaway', 4],
            ['suntukan', 4],
            ['rambol', 4],
            ['nagwawala', 4],
            ['skandalo', 3],
            ['disturbance', 3],
            ['harassment', 3],
            ['pananakot', 3],
            ['vandalism', 3],
            ['curfew', 3],
            ['lasing', 3],
            ['drunk', 3],
            ['brawl', 3],
            ['fight', 3],
            ['riot', 3],
            ['threat', 3],
            ['banta', 2],
            ['gulo', 2],
            ['away', 2],
        ],
    ];

    /**
     * Infer the closest incident category from a resident's Tagalog, Taglish, or English report.
     */
    public static function inferCategory(string $description, ?string $location = null): string
    {
        $text = mb_strtolower(trim($description.' '.($location ?? '')));
        if ($text === '') {
            return 'other';
        }

        $bestCategory = 'other';
        $bestScore = 0;

        foreach (self::AUTO_CATEGORY_RULES as $category => $rules) {
            $score = 0;
            foreach ($rules as [$needle, $weight]) {
                $matched = str_contains($needle, ' ') || str_contains($needle, '-')
                    ? str_contains($text, $needle)
                    : (bool) preg_match('/(?<![a-z0-9])'.preg_quote($needle, '/').'(?![a-z0-9])/u', $text);

                if ($matched) {
                    $score += $weight;
                }
            }

            if ($score > $bestScore) {
                $bestScore = $score;
                $bestCategory = $category;
            }
        }

        return $bestScore >= 2 ? $bestCategory : 'other';
    }

    public const TEAM_LABELS = [
        'tanod' => 'Barangay Tanod / Duty Officer',
        'maintenance' => 'Barangay Maintenance',
        'admin' => 'Barangay Secretary / Admin',
        'leadership' => 'Barangay Captain / Authorized Staff',
    ];

    protected $fillable = [
        'resident_id', 'category', 'description', 'location', 'occurred_at',
        'keep_identity_confidential', 'evidence_path', 'evidence_original_name',
        'evidence_mime', 'status', 'suggested_team', 'assigned_team', 'assigned_to',
        'assigned_at', 'responding_at', 'resolved_at', 'closed_at',
        'alert_sms_status', 'alert_email_status', 'ai_analysis', 'ai_analyzed_at',
    ];

    protected static function booted(): void
    {
        static::created(function (self $report): void {
            $report->forceFill([
                'reference_number' => 'INC-'.$report->created_at->timezone('Asia/Manila')->format('Y').'-'.str_pad((string) $report->id, 6, '0', STR_PAD_LEFT),
            ])->saveQuietly();
        });
    }

    protected function casts(): array
    {
        return [
            'occurred_at' => 'datetime',
            'keep_identity_confidential' => 'boolean',
            'assigned_at' => 'datetime',
            'responding_at' => 'datetime',
            'resolved_at' => 'datetime',
            'closed_at' => 'datetime',
            'ai_analysis' => 'array',
            'ai_analyzed_at' => 'datetime',
        ];
    }

    public function resident(): BelongsTo
    {
        return $this->belongsTo(Resident::class);
    }

    public function assignee(): BelongsTo
    {
        return $this->belongsTo(User::class, 'assigned_to');
    }

    public function updates(): HasMany
    {
        return $this->hasMany(IncidentReportUpdate::class)->oldest('id');
    }

    public function categoryLabel(): string
    {
        return self::CATEGORY_TEAMS[$this->category][0] ?? 'Other';
    }

    public function suggestedTeamLabel(): string
    {
        return self::TEAM_LABELS[$this->suggested_team] ?? self::TEAM_LABELS['admin'];
    }

    public function assignedTeamLabel(): ?string
    {
        return $this->assigned_team === null ? null : (self::TEAM_LABELS[$this->assigned_team] ?? null);
    }

    public function nextStatus(): ?string
    {
        return match ($this->status) {
            self::STATUS_ASSIGNED => self::STATUS_RESPONDING,
            self::STATUS_RESPONDING => self::STATUS_RESOLVED,
            self::STATUS_RESOLVED => self::STATUS_CLOSED,
            default => null,
        };
    }
}
