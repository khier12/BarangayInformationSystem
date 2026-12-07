<?php

namespace App\Http;

use App\Models\Payment;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Illuminate\Validation\ValidationException;

class PayPal
{
    public const SANDBOX_API_BASE = 'https://api-m.sandbox.paypal.com';

    public const LIVE_API_BASE = 'https://api-m.paypal.com';

    public function isLiveMode(): bool
    {
        return config('payments.paypal.mode') === 'live';
    }

    public function apiBaseUrl(): string
    {
        return $this->isLiveMode() ? self::LIVE_API_BASE : self::SANDBOX_API_BASE;
    }

    /** @return list<string> */
    public function allowedCheckoutHosts(): array
    {
        return $this->isLiveMode()
            ? ['www.paypal.com', 'paypal.com']
            : ['www.sandbox.paypal.com', 'sandbox.paypal.com'];
    }

    public function isConfigured(): bool
    {
        $mode = config('payments.paypal.mode');
        $clientId = trim((string) config('payments.paypal.client_id'));
        $clientSecret = trim((string) config('payments.paypal.client_secret'));

        if (! in_array($mode, ['sandbox', 'live'], true) || $clientId === '' || $clientSecret === '') {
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
    public function createOrder(Payment $payment, bool $mobile = false): array
    {
        $serviceRequest = $payment->serviceRequest;
        $description = sprintf(
            '%s (Request #%05d)',
            $serviceRequest->certificate_type ?? 'Barangay Certificate',
            $serviceRequest->id,
        );
        $returnParams = $mobile
            ? ['payment' => $payment, 'source' => 'mobile']
            : $payment;

        return $this->send('POST', '/v2/checkout/orders', [
            'intent' => 'CAPTURE',
            'purchase_units' => [[
                'reference_id' => $payment->public_id,
                'custom_id' => $payment->public_id,
                'description' => mb_substr($description, 0, 127),
                'amount' => [
                    'currency_code' => 'PHP',
                    'value' => number_format((float) $payment->amount, 2, '.', ''),
                ],
            ]],
            'payment_source' => [
                'paypal' => [
                    'experience_context' => [
                        'brand_name' => 'Barangay Kay-Anlog Connect',
                        'shipping_preference' => 'NO_SHIPPING',
                        'user_action' => 'PAY_NOW',
                        'return_url' => $this->publicUrl('payments.paypal.return', $returnParams),
                        'cancel_url' => $this->publicUrl('payments.paypal.cancel', $returnParams),
                    ],
                ],
            ],
        ], ['PayPal-Request-Id' => $payment->public_id]);
    }

    /** @return array<string, mixed> */
    public function retrieveOrder(Payment $payment): array
    {
        return $this->send('GET', '/v2/checkout/orders/'.$payment->provider_reference);
    }

    /** @return array<string, mixed> */
    public function captureOrder(Payment $payment): array
    {
        return $this->send(
            'POST',
            '/v2/checkout/orders/'.$payment->provider_reference.'/capture',
            [],
            ['PayPal-Request-Id' => 'cap-'.$payment->public_id],
        );
    }

    /**
     * @param  array<string, mixed>  $headers
     * @param  array<string, mixed>  $event
     */
    public function verifyWebhookSignature(array $headers, array $event): bool
    {
        $webhookId = trim((string) config('payments.paypal.webhook_id'));
        if ($webhookId === '') {
            return false;
        }

        $transmissionId = (string) ($headers['paypal-transmission-id'] ?? '');
        $transmissionTime = (string) ($headers['paypal-transmission-time'] ?? '');
        $certUrl = (string) ($headers['paypal-cert-url'] ?? '');
        $authAlgo = (string) ($headers['paypal-auth-algo'] ?? '');
        $transmissionSig = (string) ($headers['paypal-transmission-sig'] ?? '');

        if ($transmissionId === '' || $transmissionTime === '' || $certUrl === '' || $authAlgo === '' || $transmissionSig === '') {
            return false;
        }

        try {
            $result = $this->send('POST', '/v1/notifications/verify-webhook-signature', [
                'auth_algo' => $authAlgo,
                'cert_url' => $certUrl,
                'transmission_id' => $transmissionId,
                'transmission_sig' => $transmissionSig,
                'transmission_time' => $transmissionTime,
                'webhook_id' => $webhookId,
                'webhook_event' => $event,
            ]);
        } catch (ValidationException) {
            return false;
        }

        return strtoupper((string) ($result['verification_status'] ?? '')) === 'SUCCESS';
    }

    /** @param  array<string, mixed>  $order */
    public function extractApprovalUrl(array $order): ?string
    {
        $links = $order['links'] ?? [];
        if (! is_array($links)) {
            return null;
        }

        foreach (['payer-action', 'approve'] as $rel) {
            foreach ($links as $link) {
                if (is_array($link) && ($link['rel'] ?? null) === $rel && is_string($link['href'] ?? null)) {
                    return $link['href'];
                }
            }
        }

        return null;
    }

    public function isCheckoutUrl(string $url): bool
    {
        return filter_var($url, FILTER_VALIDATE_URL) !== false
            && parse_url($url, PHP_URL_SCHEME) === 'https'
            && in_array(parse_url($url, PHP_URL_HOST), $this->allowedCheckoutHosts(), true)
            && in_array(parse_url($url, PHP_URL_PORT), [null, 443], true)
            && parse_url($url, PHP_URL_USER) === null;
    }

    private function accessToken(): string
    {
        try {
            $response = Http::withBasicAuth(
                trim((string) config('payments.paypal.client_id')),
                trim((string) config('payments.paypal.client_secret')),
            )
                ->asForm()
                ->acceptJson()
                ->connectTimeout(5)
                ->timeout(15)
                ->withOptions(['allow_redirects' => false])
                ->post($this->apiBaseUrl().'/v1/oauth2/token', [
                    'grant_type' => 'client_credentials',
                ]);
        } catch (ConnectionException $exception) {
            Log::warning('PayPal OAuth endpoint could not be reached.', ['exception' => $exception::class]);
            throw ValidationException::withMessages([
                'payment' => 'PayPal could not be reached right now. Please try again shortly.',
            ]);
        }

        $token = $response->json('access_token');
        if (! $response->successful() || ! is_string($token) || $token === '') {
            Log::warning('PayPal OAuth authentication failed.', ['http_status' => $response->status()]);
            throw ValidationException::withMessages([
                'payment' => 'PayPal authentication failed. Please check your PayPal credentials or try again shortly.',
            ]);
        }

        return $token;
    }

    /**
     * @param  array<string, mixed>  $payload
     * @param  array<string, string>  $extraHeaders
     * @return array<string, mixed>
     */
    private function send(string $method, string $path, array $payload = [], array $extraHeaders = []): array
    {
        $token = $this->accessToken();

        try {
            $request = Http::withToken($token)
                ->acceptJson()
                ->asJson()
                ->withHeaders($extraHeaders)
                ->connectTimeout(5)
                ->timeout(20)
                ->withOptions(['allow_redirects' => false]);

            $options = [];
            if ($method === 'POST') {
                $options['body'] = $payload === [] ? '{}' : json_encode($payload, JSON_THROW_ON_ERROR);
            }

            $response = $request->send($method, $this->apiBaseUrl().$path, $options);
        } catch (ConnectionException $exception) {
            Log::warning('PayPal API could not be reached.', ['exception' => $exception::class]);
            throw ValidationException::withMessages([
                'payment' => 'PayPal could not be reached right now. Please try again shortly.',
            ]);
        }

        $json = $response->json();
        if (! $response->successful() || ! is_array($json)) {
            Log::warning('PayPal API request failed.', [
                'http_status' => $response->status(),
                'paypal_issue' => data_get($json, 'details.0.issue') ?? data_get($json, 'name'),
            ]);
            throw ValidationException::withMessages([
                'payment' => 'Online payment via PayPal is temporarily unavailable. Please try again shortly.',
            ]);
        }

        return $json;
    }
}
