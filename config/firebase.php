<?php

return [
    'project_id' => trim((string) env('FIREBASE_PROJECT_ID', '')),
    // Raw JSON or base64-encoded Firebase Service Account JSON (recommended for Render/Docker env vars)
    'credentials_json' => trim((string) env('FIREBASE_CREDENTIALS_JSON', '')),
    // Optional path to local Firebase Service Account JSON file (never commit the key file to Git)
    'credentials_path' => trim((string) env('FIREBASE_CREDENTIALS_PATH', '')),
    'urgent_channel_id' => 'kaconnect_urgent_alerts',
    'updates_channel_id' => 'kaconnect_updates',
];
