<?php

namespace App\Models;

use Database\Factories\MobileApiTokenFactory;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class MobileApiToken extends Model
{
    /** @use HasFactory<MobileApiTokenFactory> */
    use HasFactory;

    protected $fillable = [
        'user_id',
        'name',
        'token_hash',
        'last_used_at',
        'expires_at',
    ];

    protected function casts(): array
    {
        return [
            'last_used_at' => 'datetime',
            'expires_at' => 'datetime',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    /**
     * Issue a new cryptographically random bearer token for a mobile client.
     *
     * @return array{plainTextToken: string, token: self}
     */
    public static function issueFor(User $user, string $deviceName = 'kaconnect-mobile'): array
    {
        $plainSecret = bin2hex(random_bytes(32));

        $token = static::create([
            'user_id' => $user->id,
            'name' => mb_substr(trim($deviceName) !== '' ? trim($deviceName) : 'kaconnect-mobile', 0, 100),
            'token_hash' => hash('sha256', $plainSecret),
            'expires_at' => now()->addDays(30),
        ]);

        return [
            'plainTextToken' => "{$token->id}|{$plainSecret}",
            'token' => $token,
        ];
    }

    /**
     * Resolve and validate a bearer token in constant time.
     */
    public static function findValidToken(?string $bearerToken): ?self
    {
        if (! is_string($bearerToken) || trim($bearerToken) === '') {
            return null;
        }

        $trimmed = trim($bearerToken);

        if (str_contains($trimmed, '|')) {
            [$idPart, $secret] = explode('|', $trimmed, 2);

            if (! ctype_digit($idPart) || $secret === '') {
                return null;
            }

            $token = static::query()->with('user.resident.household')->find((int) $idPart);

            if ($token === null || ! hash_equals($token->token_hash, hash('sha256', $secret))) {
                return null;
            }
        } else {
            $token = static::query()
                ->with('user.resident.household')
                ->where('token_hash', hash('sha256', $trimmed))
                ->first();

            if ($token === null) {
                return null;
            }
        }

        if ($token->expires_at !== null && $token->expires_at->isPast()) {
            $token->delete();

            return null;
        }

        return $token;
    }
}
