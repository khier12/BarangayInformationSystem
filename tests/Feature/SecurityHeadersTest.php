<?php

namespace Tests\Feature;

use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class SecurityHeadersTest extends TestCase
{
    use RefreshDatabase;

    public function test_web_and_api_responses_include_hardened_security_headers(): void
    {
        $web = $this->get(route('home'))->assertOk();
        $web->assertHeader('X-Content-Type-Options', 'nosniff');
        $web->assertHeader('X-Frame-Options', 'SAMEORIGIN');
        $web->assertHeader('Referrer-Policy', 'strict-origin-when-cross-origin');
        $web->assertHeader('Permissions-Policy', 'camera=(self), geolocation=(), microphone=()');
        $web->assertHeaderMissing('X-Powered-By');

        $api = $this->getJson('/api/v1/health')->assertOk();
        $api->assertHeader('X-Content-Type-Options', 'nosniff');
        $api->assertHeader('X-Frame-Options', 'SAMEORIGIN');
        $api->assertHeaderMissing('X-Powered-By');

        $https = $this->get('https://ka-connect.onrender.com/api/v1/health')->assertOk();
        $https->assertHeader('Strict-Transport-Security', 'max-age=31536000; includeSubDomains');
    }
}
