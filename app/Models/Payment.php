<?php

namespace App\Models;

use Database\Factories\PaymentFactory;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Str;

class Payment extends Model
{
    /** @use HasFactory<PaymentFactory> */
    use HasFactory;

    public const PROVIDER_PAYPAL = 'paypal';

    public const PROVIDER_MAYA = 'maya';

    public const PROVIDER_CASH = 'cash';

    /** @var list<string> */
    public const ONLINE_PROVIDERS = [
        self::PROVIDER_MAYA,
        self::PROVIDER_PAYPAL,
    ];

    public const STATUS_PENDING = 'pending';

    public const STATUS_PAID = 'paid';

    public const STATUS_EXPIRED = 'expired';

    public const STATUS_CANCELLED = 'cancelled';

    protected $fillable = [
        'service_request_id',
        'public_id',
        'provider',
        'amount',
        'status',
        'expires_at',
        'paid_at',
        'receipt_number',
        'payment_note',
        'recorded_by',
        'provider_reference',
        'provider_payment_id',
        'provider_livemode',
        'provider_checked_at',
        'checkout_url',
    ];

    protected static function booted(): void
    {
        static::creating(function (Payment $payment): void {
            $payment->public_id ??= (string) Str::uuid();
        });
    }

    protected function casts(): array
    {
        return [
            'amount' => 'decimal:2',
            'expires_at' => 'datetime',
            'paid_at' => 'datetime',
            'provider_checked_at' => 'datetime',
            'provider_livemode' => 'boolean',
        ];
    }

    public function getRouteKeyName(): string
    {
        return 'public_id';
    }

    public function serviceRequest(): BelongsTo
    {
        return $this->belongsTo(ServiceRequest::class);
    }

    public function recorder(): BelongsTo
    {
        return $this->belongsTo(User::class, 'recorded_by');
    }

    public function isOnline(): bool
    {
        return in_array($this->provider, self::ONLINE_PROVIDERS, true);
    }

    public function providerLabel(): string
    {
        return match ($this->provider) {
            self::PROVIDER_MAYA => 'Maya / QRPh',
            self::PROVIDER_PAYPAL => 'PayPal',
            self::PROVIDER_CASH => 'Cash',
            default => ucfirst($this->provider),
        };
    }

    public function amountInCentavos(): int
    {
        [$pesos, $centavos] = explode('.', $this->amount);

        return ((int) $pesos * 100) + (int) $centavos;
    }
}
