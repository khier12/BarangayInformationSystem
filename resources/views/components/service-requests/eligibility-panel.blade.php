@props(['eligibility'])

<section {{ $attributes->merge(['class' => 'staff-request-detail-card staff-eligibility-card']) }} aria-labelledby="staff-eligibility-title">
    <div class="staff-request-card-heading staff-eligibility-heading">
        <div class="staff-eligibility-heading-main">
            <span class="staff-request-card-icon staff-eligibility-icon--{{ $eligibility['overall_status'] }}"><i data-lucide="shield-check" aria-hidden="true"></i></span>
            <div>
                <h2 id="staff-eligibility-title">Automated eligibility checks</h2>
                <p>Real-time resident, blotter, and duplicate record cross-checks</p>
            </div>
        </div>
        <span class="eligibility-pill eligibility-pill--{{ $eligibility['overall_status'] }}">{{ $eligibility['overall_label'] }}</span>
    </div>

    <ul class="staff-eligibility-list">
        @foreach ($eligibility['checks'] as $check)
            @php
                $checkIcon = match ($check['status']) {
                    'danger' => 'circle-x',
                    'warning' => 'flag',
                    'info' => 'info',
                    default => 'badge-check',
                };
            @endphp
            <li class="staff-eligibility-item staff-eligibility-item--{{ $check['status'] }}">
                <span class="staff-eligibility-item-icon staff-eligibility-item-icon--{{ $check['status'] }}" aria-hidden="true">
                    <i data-lucide="{{ $checkIcon }}"></i>
                </span>
                <div class="staff-eligibility-item-body">
                    <div class="staff-eligibility-item-top">
                        <h3>{{ $check['title'] }}</h3>
                        <span class="eligibility-badge eligibility-badge--{{ $check['status'] }}">{{ $check['badge'] }}</span>
                    </div>
                    <p>{{ $check['detail'] }}</p>
                    @if (! empty($check['links']))
                        <div class="staff-eligibility-links">
                            @foreach ($check['links'] as $link)
                                <a href="{{ $link['url'] }}" class="staff-eligibility-link">{{ $link['label'] }} <i data-lucide="arrow-right" aria-hidden="true"></i></a>
                            @endforeach
                        </div>
                    @endif
                </div>
            </li>
        @endforeach
    </ul>
</section>
