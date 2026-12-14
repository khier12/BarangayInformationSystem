<?php

return [
    'live_fetch' => filter_var(env('CIVIC_SAFETY_LIVE_FETCH', true), FILTER_VALIDATE_BOOLEAN),
    'location_label' => env('CIVIC_SAFETY_LOCATION', 'Barangay Kay-Anlog, Calamba City'),
    'latitude' => (float) env('CIVIC_SAFETY_LATITUDE', 14.178),
    'longitude' => (float) env('CIVIC_SAFETY_LONGITUDE', 121.148),
    'earthquake_radius_km' => (int) env('CIVIC_SAFETY_EQ_RADIUS_KM', 180),
    'earthquake_min_magnitude' => (float) env('CIVIC_SAFETY_EQ_MIN_MAG', 2.5),
    'earthquake_lookback_days' => (int) env('CIVIC_SAFETY_EQ_DAYS', 14),
    'cache_ttl_seconds' => (int) env('CIVIC_SAFETY_CACHE_TTL', 600),
    'email_blast_limit' => (int) env('CIVIC_SAFETY_EMAIL_LIMIT', 500),
    'auto_publish' => filter_var(env('CIVIC_SAFETY_AUTO_PUBLISH', true), FILTER_VALIDATE_BOOLEAN),
    'auto_email_blast' => filter_var(env('CIVIC_SAFETY_AUTO_EMAIL', true), FILTER_VALIDATE_BOOLEAN),
    'ai_classification_enabled' => filter_var(env('CIVIC_SAFETY_AI_ENABLED', true), FILTER_VALIDATE_BOOLEAN),
    'holidays_enabled' => filter_var(env('CIVIC_SAFETY_HOLIDAYS_ENABLED', true), FILTER_VALIDATE_BOOLEAN),
    'holiday_lookahead_days' => (int) env('CIVIC_SAFETY_HOLIDAY_LOOKAHEAD_DAYS', 1),
    'local_holidays' => [
        [
            'month_day' => '06-19',
            'name' => 'Dr. Jose Rizal Birth Anniversary (Laguna Day / Calamba Special Non-Working Holiday)',
            'scope' => 'Province of Laguna & Calamba City · Brgy. Kay-Anlog',
            'type' => 'local_holiday',
            'note' => 'Annual Special Non-Working Holiday in the Province of Laguna and Calamba City under Republic Act No. 11144 (birthplace of Dr. Jose Rizal). Classes and local government offices are suspended.',
        ],
        [
            'month_day' => '08-28',
            'name' => 'Calamba City Charter Day Anniversary',
            'scope' => 'Calamba City · Brgy. Kay-Anlog',
            'type' => 'local_holiday',
            'note' => 'Annual Calamba Cityhood / Charter Day observance. Check Calamba City LGU and Malacañang proclamations for non-working holiday and class suspension advisories.',
        ],
    ],
    'social_rss_urls' => array_values(array_filter(array_map(
        static fn (string $url): string => trim($url),
        explode(',', (string) env('CIVIC_SAFETY_SOCIAL_RSS_URLS', '')),
    ))),
    'facebook' => [
        'page_id' => trim((string) env('CIVIC_SAFETY_FB_PAGE_ID', '')),
        'access_token' => trim((string) env('CIVIC_SAFETY_FB_ACCESS_TOKEN', '')),
    ],
];
