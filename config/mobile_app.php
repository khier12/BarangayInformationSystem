<?php

return [
    'latest_version' => env('MOBILE_APP_LATEST_VERSION', '1.0.0'),
    'latest_build' => (int) env('MOBILE_APP_LATEST_BUILD', 1),
    'min_supported_version' => env('MOBILE_APP_MIN_VERSION', '1.0.0'),
    'apk_path' => public_path('downloads/kaconnect.apk'),
    'download_url' => env('MOBILE_APP_DOWNLOAD_URL', ''),
    'release_notes' => env(
        'MOBILE_APP_RELEASE_NOTES',
        'Latest improvements and fixes for Kay-Anlog Connect.'
    ),
];
