<?php

return [
    'public_url' => env('PAYMENT_PUBLIC_URL', env('APP_URL', 'http://localhost:8000')),
    'expires_minutes' => (int) env('PAYMENT_EXPIRES_MINUTES', 60),
    'paypal' => [
        'mode' => env('PAYPAL_MODE', 'sandbox'),
        'client_id' => env('PAYPAL_CLIENT_ID'),
        'client_secret' => env('PAYPAL_CLIENT_SECRET'),
        'webhook_id' => env('PAYPAL_WEBHOOK_ID'),
    ],
    'maya' => [
        'mode' => env('MAYA_MODE', 'sandbox'),
        'public_key' => env('MAYA_PUBLIC_KEY'),
        'secret_key' => env('MAYA_SECRET_KEY'),
    ],
];
