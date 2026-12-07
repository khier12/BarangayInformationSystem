<?php

namespace App\Http;

use App\Models\Payment;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Illuminate\Validation\ValidationException;

class Maya
{
    public const SANDBOX_API_BASE = 'https://pg-sandbox.paymaya.com';

    public const LIVE_API_BASE = 'https://pg.maya.ph';

    public function isLiveMode(): bool
    {
        return config('payments.maya.mode') === 'live';
    }

    public function apiBaseUrl(): string
    {
        return $this->isLiveMode() ? self::LIVE_API_BASE : self::SANDBOX_API_BASE;
    }

    /** @return list<string> */
    public function allowedCheckoutHosts(): array
    {
        return $this->isLiveMode()
            ? ['payments.maya.ph', 'payments-web.maya.ph', 'payments.paymaya.com']
            : ['payments-web-sandbox.maya.ph', 'payments-sandbox.maya.ph', 'payments-v2-sandbox.paymaya.com'];
    }

    public function isConfigured(): bool
    {
        $mode = config('payments.maya.mode');
        $publicKey = trim((string) config('payments.maya.public_key'));
        $secretKey = trim((string) config('payments.maya.secret_key'));

        if (! in_array($mode, ['sandbox', 'live'], true) || $publicKey === '' || $secretKey === '') {
            return false;
        }

        $publicUrl = $this->basePublicUrl();
        $host = parse_url($publicUrl, PHP_URL_HOST);
        $scheme = parse_url($publicUrl, PHP_URL_SCHEME);

        if (filter_var($publicUrl, FILTER_VALIDATE_URL) === false || ! is_string($host) || $host === '') {
            return false;
        }

        if ($this->isLiveMode()) {
            return $scheme === 'https'
                && $host !== 'localhost'
                && (! filter_var($host, FILTER_VALIDATE_IP)
                    || filter_var($host, FILTER_VALIDATE_IP, FILTER_FLAG_NO_PRIV_RANGE | FILTER_FLAG_NO_RES_RANGE) !== false)
                && parse_url($publicUrl, PHP_URL_USER) === null
                && parse_url($publicUrl, PHP_URL_QUERY) === null
                && parse_url($publicUrl, PHP_URL_FRAGMENT) === null;
        }

        return in_array($scheme, ['http', 'https'], true);
    }

    public function basePublicUrl(): string
    {
        $configured = trim((string) config('payments.public_url'));

        return rtrim($configured !== '' ? $configured : (string) config('app.url', 'http://localhost:8000'), '/');
    }

    public function publicUrl(string $routeName, mixed $parameters): string
    {
        return $this->basePublicUrl().route($routeName, $parameters, false);
    }

    /** @return array<string, mixed> */
    public function createCheckout(Payment $payment, bool $mobile = false): array
    {
        $payment->loadMissing('serviceRequest.resident.user');
        $serviceRequest = $payment->serviceRequest;
        $resident = $serviceRequest->resident;

        $amount = round((float) $payment->amount, 2);
        $itemName = mb_substr($serviceRequest->certificate_type ?? 'Barangay Certificate', 0, 120);
        $requestCode = sprintf('REQ-%05d', $serviceRequest->id);
        $returnParams = $mobile
            ? ['payment' => $payment, 'source' => 'mobile']
            : ['payment' => $payment];

        $payload = [
            'totalAmount' => [
                'value' => $amount,
                'currency' => 'PHP',
            ],
            'items' => [[
                'name' => $itemName,
                'quantity' => 1,
                'code' => $requestCode,
                'description' => mb_substr("{$itemName} ({$requestCode})", 0, 127),
                'amount' => [
                    'value' => $amount,
                ],
                'totalAmount' => [
                    'value' => $amount,
                ],
            ]],
            'redirectUrl' => [
                'success' => $this->publicUrl('payments.maya.return', $returnParams),
                'failure' => $this->publicUrl('payments.maya.failure', $returnParams),
                'cancel' => $this->publicUrl('payments.maya.cancel', $returnParams),
            ],
            'requestReferenceNumber' => $payment->public_id,
        ];

        $buyer = $this->buyerPayload($resident);
        if ($buyer !== null) {
            $payload['buyer'] = $buyer;
        }

        return $this->send(
            'POST',
            '/checkout/v1/checkouts',
            trim((string) config('payments.maya.public_key')),
            $payload,
        );
    }

    /** @return array<string, mixed> */
    public function retrieveCheckout(Payment $payment): array
    {
        return $this->send(
            'GET',
            '/checkout/v1/checkouts/'.$payment->provider_reference,
            trim((string) config('payments.maya.secret_key')),
        );
    }

    public function isCheckoutUrl(string $url): bool
    {
        return filter_var($url, FILTER_VALIDATE_URL) !== false
            && parse_url($url, PHP_URL_SCHEME) === 'https'
            && in_array(parse_url($url, PHP_URL_HOST), $this->allowedCheckoutHosts(), true)
            && in_array(parse_url($url, PHP_URL_PORT), [null, 443], true)
            && parse_url($url, PHP_URL_USER) === null;
    }

    /** @return array<string, mixed>|null */
    private function buyerPayload(mixed $resident): ?array
    {
        if ($resident === null) {
            return null;
        }

        $firstName = trim((string) ($resident->first_name ?? ''));
        $lastName = trim((string) ($resident->last_name ?? ''));
        $email = trim((string) ($resident->user?->email ?? ''));
        $phone = trim((string) ($resident->contact_number ?? ''));

        $buyer = [];
        if ($firstName !== '') {
            $buyer['firstName'] = mb_substr($firstName, 0, 50);
        }
        if ($lastName !== '') {
            $buyer['lastName'] = mb_substr($lastName, 0, 50);
        }

        $contact = [];
        if ($email !== '' && filter_var($email, FILTER_VALIDATE_EMAIL) !== false) {
            $contact['email'] = $email;
        }
        if ($phone !== '') {
            $digits = preg_replace('/\D+/', '', $phone) ?? '';
            if (strlen($digits) >= 10 && strlen($digits) <= 13) {
                $contact['phone'] = str_starts_with($digits, '09')
                    ? '+63'.substr($digits, 1)
                    : (str_starts_with($digits, '63') ? '+'.$digits : $digits);
            }
        }
        if ($contact !== []) {
            $buyer['contact'] = $contact;
        }

        return $buyer !== [] ? $buyer : null;
    }

    /**
     * @param  array<string, mixed>  $payload
     * @return array<string, mixed>
     */
    private function send(string $method, string $path, string $apiKey, array $payload = []): array
    {
        try {
            $request = Http::withBasicAuth($apiKey, '')
                ->acceptJson()
                ->asJson()
                ->connectTimeout(5)
                ->timeout(20)
                ->withOptions(['allow_redirects' => false]);

            $options = [];
            if ($method === 'POST') {
                $options['body'] = $payload === [] ? '{}' : json_encode($payload, JSON_THROW_ON_ERROR);
            }

            $response = $request->send($method, $this->apiBaseUrl().$path, $options);
        } catch (ConnectionException $exception) {
            Log::warning('Maya API could not be reached.', ['exception' => $exception::class]);
            throw ValidationException::withMessages([
                'payment' => 'Maya / QRPh could not be reached right now. Please try again shortly.',
            ]);
        }

        $json = $response->json();
        if (! $response->successful() || ! is_array($json)) {
            Log::warning('Maya API request failed.', [
                'http_status' => $response->status(),
                'maya_code' => data_get($json, 'code'),
            ]);
            throw ValidationException::withMessages([
                'payment' => 'Online payment via Maya / QRPh is temporarily unavailable. Please try again shortly.',
            ]);
        }

        return $json;
    }
}
