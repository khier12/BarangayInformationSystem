<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class CivicFeedAnalysis extends Model
{
    public const STATUS_ALL_CLASSES_SUSPENDED = 'all_classes_suspended';

    public const STATUS_F2F_SUSPENDED = 'f2f_suspended';

    public const STATUS_HOLIDAY = 'holiday';

    public const STATUS_LIFTED = 'lifted';

    public const STATUS_NOT_APPLICABLE = 'not_applicable';

    public const VALID_STATUSES = [
        self::STATUS_ALL_CLASSES_SUSPENDED,
        self::STATUS_F2F_SUSPENDED,
        self::STATUS_HOLIDAY,
        self::STATUS_LIFTED,
        self::STATUS_NOT_APPLICABLE,
    ];

    protected $fillable = [
        'source_key',
        'external_id',
        'content_hash',
        'source_title',
        'source_url',
        'status',
        'applies_to_kayanlog',
        'effective_date',
        'levels_scope',
        'reason',
        'ai_model',
        'raw_result',
        'barangay_advisory_id',
        'analyzed_at',
    ];

    protected function casts(): array
    {
        return [
            'applies_to_kayanlog' => 'boolean',
            'effective_date' => 'date',
            'raw_result' => 'array',
            'analyzed_at' => 'datetime',
        ];
    }

    public function advisory(): BelongsTo
    {
        return $this->belongsTo(BarangayAdvisory::class, 'barangay_advisory_id');
    }

    public function isPublishable(): bool
    {
        return $this->applies_to_kayanlog
            && in_array($this->status, [
                self::STATUS_ALL_CLASSES_SUSPENDED,
                self::STATUS_F2F_SUSPENDED,
                self::STATUS_HOLIDAY,
            ], true);
    }

    public function isLifted(): bool
    {
        return $this->status === self::STATUS_LIFTED;
    }
}
