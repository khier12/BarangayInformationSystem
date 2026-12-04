<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasOne;

class Certificate extends Model
{
    use HasFactory;

    protected $fillable = [
        'resident_id',
        'certificate_type',
        'purpose',
        'fee',
        'date_issued',
    ];

    protected function casts(): array
    {
        return [
            'date_issued' => 'date',
            'fee' => 'decimal:2',
        ];
    }

    public function resident(): BelongsTo
    {
        return $this->belongsTo(Resident::class);
    }

    public function serviceRequest(): HasOne
    {
        return $this->hasOne(ServiceRequest::class, 'certificate_id');
    }

    public function controlNumber(): string
    {
        return 'CERT-'.str_pad((string) $this->id, 4, '0', STR_PAD_LEFT);
    }
}
