@props([
    'safety' => [],
    'advisories' => collect(),
    'compact' => false,
])

@php
    $weather = is_array($safety['weather'] ?? null) ? $safety['weather'] : [];
    $air = is_array($safety['air_quality'] ?? null) ? $safety['air_quality'] : [];
    $quakes = is_array($safety['earthquakes'] ?? null) ? $safety['earthquakes'] : [];
    $news = is_array($safety['suspension_news'] ?? null) ? $safety['suspension_news'] : [];
    $overallLevel = (string) ($safety['overall_level'] ?? 'ok');
    $overallLabel = (string) ($safety['overall_label'] ?? 'Normal Civic Conditions');
    $hasAdvisories = $advisories instanceof \Illuminate\Support\Collection ? $advisories->isNotEmpty() : ! empty($advisories);
    $hasLiveSensors = (bool) ($safety['live'] ?? false);
@endphp

@if ($hasAdvisories || $hasLiveSensors)
    <div {{ $attributes->merge(['class' => 'civic-safety-stack'.($compact ? ' civic-safety-compact' : '')]) }}>
        @if ($hasAdvisories)
            <div class="advisory-alert-list" role="region" aria-label="Active official barangay advisories">
                @foreach ($advisories as $advisory)
                    @php
                        $sev = in_array($advisory->severity, ['danger', 'warning', 'info'], true) ? $advisory->severity : 'info';
                        $icon = match ($advisory->category) {
                            \App\Models\BarangayAdvisory::CATEGORY_CLASS_SUSPENSION => 'megaphone',
                            \App\Models\BarangayAdvisory::CATEGORY_WEATHER => 'cloud-rain',
                            \App\Models\BarangayAdvisory::CATEGORY_TAAL_VOG => 'wind',
                            \App\Models\BarangayAdvisory::CATEGORY_EARTHQUAKE => 'activity',
                            default => 'info',
                        };
                    @endphp
                    <article class="advisory-alert-card advisory-alert-card--{{ $sev }}">
                        <span class="advisory-alert-icon"><i data-lucide="{{ $icon }}" aria-hidden="true"></i></span>
                        <div class="advisory-alert-body">
                            <div class="advisory-alert-badges">
                                <span class="advisory-pill advisory-pill--{{ $sev }}">{{ $advisory->severityLabel() }}</span>
                                <span class="advisory-pill advisory-pill--neutral">{{ $advisory->categoryLabel() }}</span>
                                @if ($advisory->is_auto_suggested)
                                    <span class="advisory-pill advisory-pill--ok">Auto-Detected</span>
                                @endif
                            </div>
                            <h3>{{ $advisory->title }}</h3>
                            <p>{{ $advisory->message }}</p>
                            <div class="advisory-alert-meta">
                                @if ($advisory->affected_scope)
                                    <span>Scope: <strong>{{ $advisory->affected_scope }}</strong></span>
                                @endif
                                @if ($advisory->source_label)
                                    <span>Source: <strong>{{ $advisory->source_label }}</strong></span>
                                @endif
                                <span>Posted {{ ($advisory->published_at ?? $advisory->created_at)?->timezone('Asia/Manila')->format('M j, Y · g:i A') }}</span>
                                @if ($advisory->source_url)
                                    <a href="{{ $advisory->source_url }}" target="_blank" rel="noopener noreferrer">Official reference</a>
                                @endif
                            </div>
                        </div>
                    </article>
                @endforeach
            </div>
        @endif

        @if ($hasLiveSensors)
            <section class="civic-monitor-card" aria-label="Barangay Kay-Anlog live civic safety monitor">
                <div class="civic-monitor-head">
                    <div class="civic-monitor-title">
                        <span class="civic-monitor-title-icon"><i data-lucide="shield-check" aria-hidden="true"></i></span>
                        <div>
                            <h2>Kay-Anlog Live Civic Safety Monitor</h2>
                            <p>Real-time PAGASA heat index, Taal Vog air quality, USGS seismic feed &amp; automatic Calamba #WalangPasok social/news detection</p>
                        </div>
                    </div>
                    <div class="civic-monitor-status">
                        <span class="advisory-pill advisory-pill--{{ $overallLevel === 'danger' ? 'danger' : ($overallLevel === 'warning' ? 'warning' : 'ok') }}">{{ $overallLabel }}</span>
                    </div>
                </div>

                <div class="civic-sensor-grid">
                    <div class="civic-sensor-tile {{ in_array($weather['level'] ?? 'ok', ['warning', 'danger'], true) ? 'civic-sensor-tile--'.$weather['level'] : '' }}">
                        <span class="civic-sensor-label"><span>Heat Index &amp; Weather</span><i data-lucide="thermometer" aria-hidden="true"></i></span>
                        @if ($weather['available'] ?? false)
                            <span class="civic-sensor-value">{{ number_format((float) $weather['heat_index_c'], 1) }}°C · {{ $weather['heat_category'] }}</span>
                            <span class="civic-sensor-sub">{{ $weather['condition_label'] }} ({{ number_format((float) $weather['temperature_c'], 1) }}°C) · Peak {{ number_format((float) $weather['peak_heat_index_c'], 1) }}°C · Rain {{ (int) ($weather['rain_probability_pct'] ?? 0) }}%</span>
                        @else
                            <span class="civic-sensor-value">Unavailable</span>
                            <span class="civic-sensor-sub">Open-Meteo weather feed will retry shortly.</span>
                        @endif
                    </div>

                    <div class="civic-sensor-tile {{ in_array($air['level'] ?? 'ok', ['warning', 'danger'], true) ? 'civic-sensor-tile--'.$air['level'] : '' }}">
                        <span class="civic-sensor-label"><span>Taal Vog &amp; Air Quality</span><i data-lucide="wind" aria-hidden="true"></i></span>
                        @if ($air['available'] ?? false)
                            <span class="civic-sensor-value">AQI {{ (int) $air['us_aqi'] }} · {{ $air['category'] }}</span>
                            <span class="civic-sensor-sub">PM2.5 {{ number_format((float) $air['pm2_5'], 1) }} · PM10 {{ number_format((float) $air['pm10'], 1) }} · SO₂ {{ number_format((float) $air['so2'], 1) }} µg/m³</span>
                        @else
                            <span class="civic-sensor-value">Unavailable</span>
                            <span class="civic-sensor-sub">Air quality telemetry will retry shortly.</span>
                        @endif
                    </div>

                    <div class="civic-sensor-tile {{ in_array($quakes['level'] ?? 'ok', ['warning', 'danger'], true) ? 'civic-sensor-tile--'.$quakes['level'] : '' }}">
                        <span class="civic-sensor-label"><span>Seismic (USGS 180 km)</span><i data-lucide="activity" aria-hidden="true"></i></span>
                        @if (($quakes['available'] ?? false) && is_array($quakes['latest'] ?? null))
                            <span class="civic-sensor-value">M{{ number_format((float) $quakes['latest']['magnitude'], 1) }} · {{ $quakes['latest']['occurred_human'] }}</span>
                            <span class="civic-sensor-sub">{{ $quakes['latest']['place'] }}@if ($quakes['latest']['distance_km'] !== null) ({{ $quakes['latest']['distance_km'] }} km away)@endif</span>
                        @elseif ($quakes['available'] ?? false)
                            <span class="civic-sensor-value">No recent tremors</span>
                            <span class="civic-sensor-sub">No M2.5+ quakes recorded near Calamba in the past 14 days.</span>
                        @else
                            <span class="civic-sensor-value">Unavailable</span>
                            <span class="civic-sensor-sub">USGS seismic feed will retry shortly.</span>
                        @endif
                    </div>

                    <div class="civic-sensor-tile {{ ($news['detected'] ?? false) ? 'civic-sensor-tile--warning' : '' }}">
                        <span class="civic-sensor-label"><span>Walang Pasok Watch</span><i data-lucide="megaphone" aria-hidden="true"></i></span>
                        @if (($news['detected'] ?? false) && ! empty($news['items'][0]))
                            <span class="civic-sensor-value">Suspension report found</span>
                            <span class="civic-sensor-sub">
                                {{ \Illuminate\Support\Str::limit($news['items'][0]['title'], 78) }}
                                @if (! empty($news['items'][0]['url']))
                                    <a href="{{ $news['items'][0]['url'] }}" target="_blank" rel="noopener noreferrer">Read</a>
                                @endif
                            </span>
                        @else
                            <span class="civic-sensor-value">No suspension detected</span>
                            <span class="civic-sensor-sub">Automatically scanning Calamba / Laguna social &amp; news feeds for #WalangPasok announcements.</span>
                        @endif
                    </div>
                </div>
            </section>
        @endif
    </div>
@endif
