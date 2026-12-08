<?php

namespace App\Support;

use App\Models\MobileDeviceToken;
use App\Models\User;
use Illuminate\Http\Client\Pool;
use Illuminate\Http\Client\Response;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Throwable;

class FirebaseCloudMessaging
{
    private const OAUTH_TOKEN_URL = 'https://oauth2.googleapis.com/token';

    private const FCM_SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';

    private const ACCESS_TOKEN_CACHE_KEY = 'firebase.fcm.access_token.v1';

    /** @var array{project_id: string, client_email: string, private_key: string}|null */
    private ?array $resolvedCredentials = null;

    private bool $credentialsLoaded = false;

    public function isConfigured(): bool
    {
        return $this->credentials() !== null;
    }

    /**
     * Send a push notification to all registered devices for a specific user.
     *
     * @param  array<string, scalar|null>  $data
     */
    public function sendToUser(User|int $user, string $title, string $body, array $data = [], bool $urgent = false): int
    {
        $userId = $user instanceof User ? $user->id : $user;
        $tokens = MobileDeviceToken::query()
            ->where('user_id', $userId)
            ->pluck('token')
            ->all();

        if ($tokens === []) {
            return 0;
        }

        return $this->sendToTokens($tokens, $title, $body, $data, $urgent)['sent'];
    }

    /**
     * Broadcast a push notification to every registered resident device.
     *
     * @param  array<string, scalar|null>  $data
     */
    public function sendToAllResidents(string $title, string $body, array $data = [], bool $urgent = false): int
    {
        $tokens = MobileDeviceToken::query()
            ->whereHas('user', static fn ($q) => $q->where('role', 'resident'))
            ->pluck('token')
            ->all();

        if ($tokens === []) {
            return 0;
        }

        return $this->sendToTokens($tokens, $title, $body, $data, $urgent)['sent'];
    }

    /**
     * Send a notification to a list of FCM device tokens via FCM HTTP v1 API.
     * Automatically prunes stale/unregistered tokens returned by Firebase.
     *
     * @param  list<string>  $tokens
     * @param  array<string, scalar|null>  $data
     * @return array{sent: int, failed: int, pruned: int}
     */
    public function sendToTokens(array $tokens, string $title, string $body, array $data = [], bool $urgent = false): array
    {
        $tokens = array_values(array_unique(array_filter(array_map(
            static fn (mixed $t): string => is_string($t) ? trim($t) : '',
            $tokens,
        ))));

        if ($tokens === []) {
            return ['sent' => 0, 'failed' => 0, 'pruned' => 0];
        }

        $creds = $this->credentials();
        if ($creds === null) {
            return ['sent' => 0, 'failed' => 0, 'pruned' => 0];
        }

        $accessToken = $this->accessToken($creds);
        if ($accessToken === null) {
            return ['sent' => 0, 'failed' => count($tokens), 'pruned' => 0];
        }

        $endpoint = sprintf('https://fcm.googleapis.com/v1/projects/%s/messages:send', $creds['project_id']);
        $channelId = (string) config(
            $urgent ? 'firebase.urgent_channel_id' : 'firebase.updates_channel_id',
            $urgent ? 'kaconnect_urgent_alerts' : 'kaconnect_updates',
        );

        $stringData = [];
        foreach ($data as $key => $value) {
            if ($value !== null) {
                $stringData[(string) $key] = (string) $value;
            }
        }
        $stringData['channel_id'] = $channelId;
        $stringData['urgent'] = $urgent ? '1' : '0';

        $sent = 0;
        $failed = 0;
        $staleTokens = [];

        foreach (array_chunk($tokens, 20) as $batch) {
            try {
                $responses = Http::pool(function (Pool $pool) use ($batch, $endpoint, $accessToken, $title, $body, $stringData, $channelId, $urgent): array {
                    $requests = [];
                    foreach ($batch as $idx => $token) {
                        $requests[] = $pool->as("t_{$idx}")
                            ->withToken($accessToken)
                            ->acceptJson()
                            ->asJson()
                            ->connectTimeout(5)
                            ->timeout(10)
                            ->post($endpoint, [
                                'message' => [
                                    'token' => $token,
                                    'notification' => [
                                        'title' => mb_substr(trim($title), 0, 140),
                                        'body' => mb_substr(trim($body), 0, 480),
                                    ],
                                    'data' => $stringData,
                                    'android' => [
                                        'priority' => 'HIGH',
                                        'ttl' => $urgent ? '43200s' : '86400s',
                                        'notification' => [
                                            'channel_id' => $channelId,
                                            'color' => $urgent ? '#A32828' : '#276747',
                                            'sound' => 'default',
                                            'default_vibrate_timings' => true,
                                            'notification_priority' => $urgent ? 'PRIORITY_MAX' : 'PRIORITY_HIGH',
                                        ],
                                    ],
                                ],
                            ]);
                    }

                    return $requests;
                });
            } catch (Throwable $exception) {
                Log::warning('FCM push batch request failed.', ['exception' => $exception::class]);
                $failed += count($batch);

                continue;
            }

            foreach ($batch as $idx => $token) {
                $response = $responses["t_{$idx}"] ?? null;
                if ($response instanceof Response && $response->successful()) {
                    $sent++;

                    continue;
                }

                $failed++;
                if ($response instanceof Response && $this->isUnregisteredTokenResponse($response)) {
                    $staleTokens[] = $token;
                }
            }
        }

        $pruned = 0;
        if ($staleTokens !== []) {
            $pruned = MobileDeviceToken::query()->whereIn('token', $staleTokens)->delete();
        }

        return ['sent' => $sent, 'failed' => $failed, 'pruned' => $pruned];
    }

    /** @return array{project_id: string, client_email: string, private_key: string}|null */
    private function credentials(): ?array
    {
        if ($this->credentialsLoaded) {
            return $this->resolvedCredentials;
        }
        $this->credentialsLoaded = true;

        $raw = trim((string) config('firebase.credentials_json', ''));
        if ($raw === '') {
            $path = trim((string) config('firebase.credentials_path', ''));
            if ($path !== '' && is_file($path) && is_readable($path)) {
                $raw = trim((string) file_get_contents($path));
            }
        }

        if ($raw === '') {
            return null;
        }

        if (! str_starts_with($raw, '{')) {
            $decodedB64 = base64_decode($raw, true);
            if (is_string($decodedB64) && str_starts_with(trim($decodedB64), '{')) {
                $raw = trim($decodedB64);
            }
        }

        $parsed = json_decode($raw, true);
        if (! is_array($parsed)) {
            Log::warning('Firebase credentials JSON could not be parsed.');

            return null;
        }

        $projectId = trim((string) (config('firebase.project_id') ?: ($parsed['project_id'] ?? '')));
        $clientEmail = trim((string) ($parsed['client_email'] ?? ''));
        $privateKey = str_replace('\n', "\n", (string) ($parsed['private_key'] ?? ''));

        if ($projectId === '' || $clientEmail === '' || ! str_contains($privateKey, 'BEGIN')) {
            return null;
        }

        $this->resolvedCredentials = [
            'project_id' => $projectId,
            'client_email' => $clientEmail,
            'private_key' => $privateKey,
        ];

        return $this->resolvedCredentials;
    }

    /** @param  array{project_id: string, client_email: string, private_key: string}  $creds */
    private function accessToken(#[\SensitiveParameter] array $creds): ?string
    {
        $cacheKey = self::ACCESS_TOKEN_CACHE_KEY.':'.hash('sha256', $creds['project_id'].'|'.$creds['client_email']);
        $cached = Cache::get($cacheKey);
        if (is_string($cached) && $cached !== '') {
            return $cached;
        }

        $assertion = $this->createJwtAssertion($creds['client_email'], $creds['private_key']);
        if ($assertion === null) {
            return null;
        }

        try {
            $response = Http::asForm()
                ->acceptJson()
                ->connectTimeout(5)
                ->timeout(10)
                ->post(self::OAUTH_TOKEN_URL, [
                    'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
                    'assertion' => $assertion,
                ]);
        } catch (Throwable $exception) {
            Log::warning('Firebase OAuth2 token exchange failed.', ['exception' => $exception::class]);

            return null;
        }

        if (! $response->successful()) {
            Log::warning('Firebase OAuth2 token exchange rejected.', ['status' => $response->status()]);

            return null;
        }

        $token = $response->json('access_token');
        $expiresIn = (int) ($response->json('expires_in') ?? 3600);
        if (! is_string($token) || $token === '') {
            return null;
        }

        Cache::put($cacheKey, $token, max(60, $expiresIn - 300));

        return $token;
    }

    private function createJwtAssertion(string $clientEmail, #[\SensitiveParameter] string $privateKey): ?string
    {
        $now = time();
        $header = $this->base64UrlEncode((string) json_encode(['alg' => 'RS256', 'typ' => 'JWT']));
        $claims = $this->base64UrlEncode((string) json_encode([
            'iss' => $clientEmail,
            'scope' => self::FCM_SCOPE,
            'aud' => self::OAUTH_TOKEN_URL,
            'iat' => $now,
            'exp' => $now + 3600,
        ]));

        $signingInput = "{$header}.{$claims}";
        $signature = '';
        $signed = @openssl_sign($signingInput, $signature, $privateKey, OPENSSL_ALGO_SHA256);
        if (! $signed || $signature === '') {
            Log::warning('Firebase Service Account JWT signing failed.');

            return null;
        }

        return "{$signingInput}.".$this->base64UrlEncode($signature);
    }

    private function isUnregisteredTokenResponse(Response $response): bool
    {
        if (! in_array($response->status(), [400, 404], true)) {
            return false;
        }

        $body = strtoupper($response->body());

        return str_contains($body, 'UNREGISTERED')
            || str_contains($body, 'NOT_FOUND')
            || str_contains($body, 'REGISTRATION-TOKEN-NOT-REGISTERED');
    }

    private function base64UrlEncode(string $value): string
    {
        return rtrim(strtr(base64_encode($value), '+/', '-_'), '=');
    }
}
