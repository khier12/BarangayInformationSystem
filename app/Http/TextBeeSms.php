<?php

namespace App\Http;

use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

class TextBeeSms
{
    public function isConfigured(): bool
    {
        return filled(config('services.textbee.url'))
            && filled(config('services.textbee.api_key'))
            && filled(config('services.textbee.device_id'));
    }

    public function formatE164(string $phoneNumber): string
    {
        $trimmed = trim($phoneNumber);

        return str_starts_with($trimmed, '+') ? $trimmed : '+'.$trimmed;
    }

    /**
     * @return 'submitted'|'failed'|'unconfirmed'
     */
    public function send(string $phoneNumber, string $message): string
    {
        $baseUrl = rtrim((string) config('services.textbee.url'), '/');
        $deviceId = urlencode((string) config('services.textbee.device_id'));

        try {
            $response = Http::withHeaders([
                'x-api-key' => (string) config('services.textbee.api_key'),
            ])
                ->asJson()
                ->acceptJson()
                ->connectTimeout(3)
                ->timeout(10)
                ->withOptions(['allow_redirects' => false])
                ->post("{$baseUrl}/gateway/devices/{$deviceId}/send-sms", [
                    'recipients' => [$this->formatE164($phoneNumber)],
                    'message' => $message,
                ]);
        } catch (ConnectionException $exception) {
            Log::warning('TextBee SMS submission could not be confirmed.', [
                'reason' => 'connection_failed',
                'exception' => $exception::class,
            ]);

            return 'unconfirmed';
        }

        if ($response->clientError() && $response->status() !== 408) {
            Log::warning('TextBee SMS rejected a submission.', [
                'http_status' => $response->status(),
                'provider_message' => $response->json('message') ?? $response->json('data.message'),
            ]);

            return 'failed';
        }

        if (! $response->successful()) {
            Log::warning('TextBee SMS submission could not be confirmed.', [
                'reason' => 'unexpected_http_status',
                'http_status' => $response->status(),
                'provider_message' => $response->json('message') ?? $response->json('data.message'),
            ]);

            return 'unconfirmed';
        }

        $success = $response->json('data.success') ?? $response->json('success');

        if ($success === true || ($success === null && $response->status() === 201)) {
            return 'submitted';
        }

        if ($success === false) {
            Log::warning('TextBee SMS returned an error response.', [
                'http_status' => $response->status(),
                'provider_message' => $response->json('data.message') ?? $response->json('message'),
            ]);

            return 'failed';
        }

        Log::warning('TextBee SMS returned an unconfirmed submission status.', [
            'http_status' => $response->status(),
        ]);

        return 'unconfirmed';
    }
}
