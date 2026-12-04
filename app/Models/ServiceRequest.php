<?php

namespace App\Models;

use Database\Factories\ServiceRequestFactory;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;

class ServiceRequest extends Model
{
    /** @use HasFactory<ServiceRequestFactory> */
    use HasFactory;

    public const TYPE_CERTIFICATE = 'certificate';

    public const TYPE_BLOTTER = 'blotter';

    public const STATUS_PENDING = 'Pending';

    public const STATUS_AWAITING_PAYMENT = 'Awaiting Payment';

    public const STATUS_COMPLETED = 'Completed';

    public const STATUS_DECLINED = 'Declined';

    protected $fillable = [
        'resident_id', 'type', 'certificate_type', 'purpose', 'fee_amount', 'respondent', 'incident',
        'incident_date', 'status', 'response_note', 'reviewed_by', 'reviewed_at',
        'certificate_id', 'blotter_id',
    ];

    protected function casts(): array
    {
        return [
            'incident_date' => 'date',
            'reviewed_at' => 'datetime',
            'fee_amount' => 'decimal:2',
        ];
    }

    public function resident(): BelongsTo
    {
        return $this->belongsTo(Resident::class);
    }

    public function reviewer(): BelongsTo
    {
        return $this->belongsTo(User::class, 'reviewed_by');
    }

    public function certificate(): BelongsTo
    {
        return $this->belongsTo(Certificate::class);
    }

    public function blotter(): BelongsTo
    {
        return $this->belongsTo(Blotter::class);
    }

    public function payments(): HasMany
    {
        return $this->hasMany(Payment::class);
    }

    public function latestPayment(): HasOne
    {
        return $this->hasOne(Payment::class)->latestOfMany();
    }

    public function referenceCode(): string
    {
        $year = $this->created_at?->timezone('Asia/Manila')->format('Y') ?? now('Asia/Manila')->format('Y');
        $prefix = $this->type === self::TYPE_BLOTTER ? 'BLT' : 'REQ';

        return $prefix.'-'.$year.'-'.str_pad((string) $this->id, 4, '0', STR_PAD_LEFT);
    }

    public function isForPickup(): bool
    {
        return $this->type === self::TYPE_CERTIFICATE
            && $this->status === self::STATUS_COMPLETED
            && $this->certificate !== null
            && ! $this->certificate->isReleased();
    }

    public function isReleased(): bool
    {
        return $this->type === self::TYPE_CERTIFICATE
            && $this->status === self::STATUS_COMPLETED
            && $this->certificate !== null
            && $this->certificate->isReleased();
    }

    public function displayStatus(): string
    {
        if ($this->type === self::TYPE_CERTIFICATE && $this->status === self::STATUS_COMPLETED && $this->certificate !== null) {
            return $this->certificate->isReleased() ? 'Released' : 'For Pickup';
        }

        if ($this->type === self::TYPE_BLOTTER && $this->status === self::STATUS_COMPLETED && $this->blotter !== null) {
            return $this->blotter->statusLabel();
        }

        return $this->status;
    }
}
