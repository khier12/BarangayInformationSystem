<?php

namespace App\Models;

use Database\Factories\BarangayAdvisoryFactory;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class BarangayAdvisory extends Model
{
    /** @use HasFactory<BarangayAdvisoryFactory> */
    use HasFactory;

    public const CATEGORY_CLASS_SUSPENSION = 'class_suspension';

    public const CATEGORY_WEATHER = 'weather';

    public const CATEGORY_TAAL_VOG = 'taal_vog';

    public const CATEGORY_EARTHQUAKE = 'earthquake';

    public const CATEGORY_GENERAL = 'general';

    /** @var array<string, string> */
    public const CATEGORY_LABELS = [
        self::CATEGORY_CLASS_SUSPENSION => 'Walang Pasok / Class Suspension',
        self::CATEGORY_WEATHER => 'Weather & Heat Advisory',
        self::CATEGORY_TAAL_VOG => 'Taal Vog & Air Quality',
        self::CATEGORY_EARTHQUAKE => 'Earthquake Safety',
        self::CATEGORY_GENERAL => 'Barangay Announcement',
    ];

    public const SEVERITY_INFO = 'info';

    public const SEVERITY_WARNING = 'warning';

    public const SEVERITY_DANGER = 'danger';

    /** @var list<string> */
    public const SEVERITIES = [
        self::SEVERITY_INFO,
        self::SEVERITY_WARNING,
        self::SEVERITY_DANGER,
    ];

    protected $fillable = [
        'title',
        'category',
        'severity',
        'message',
        'affected_scope',
        'source_label',
        'source_url',
        'is_active',
        'is_auto_suggested',
        'fingerprint',
        'published_by',
        'published_at',
        'expires_at',
        'emails_sent_count',
    ];

    protected function casts(): array
    {
        return [
            'is_active' => 'boolean',
            'is_auto_suggested' => 'boolean',
            'published_at' => 'datetime',
            'expires_at' => 'datetime',
            'emails_sent_count' => 'integer',
        ];
    }

    public function publisher(): BelongsTo
    {
        return $this->belongsTo(User::class, 'published_by');
    }

    /**
     * @param  Builder<self>  $query
     * @return Builder<self>
     */
    public function scopeActive(Builder $query): Builder
    {
        return $query
            ->where('is_active', true)
            ->where(function (Builder $q): void {
                $q->whereNull('expires_at')->orWhere('expires_at', '>', now());
            });
    }

    public function categoryLabel(): string
    {
        return self::CATEGORY_LABELS[$this->category] ?? self::CATEGORY_LABELS[self::CATEGORY_GENERAL];
    }

    public function severityLabel(): string
    {
        return match ($this->severity) {
            self::SEVERITY_DANGER => 'Urgent Alert',
            self::SEVERITY_WARNING => 'Advisory',
            default => 'Information',
        };
    }

    /** @return array<string, mixed> */
    public function toApiArray(): array
    {
        return [
            'id' => $this->id,
            'title' => $this->title,
            'category' => $this->category,
            'category_label' => $this->categoryLabel(),
            'severity' => $this->severity,
            'severity_label' => $this->severityLabel(),
            'message' => $this->message,
            'affected_scope' => $this->affected_scope,
            'source_label' => $this->source_label,
            'source_url' => $this->source_url,
            'is_auto_suggested' => (bool) $this->is_auto_suggested,
            'published_at' => ($this->published_at ?? $this->created_at)?->toIso8601String(),
            'expires_at' => $this->expires_at?->toIso8601String(),
        ];
    }
}
