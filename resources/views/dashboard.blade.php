@extends('layouts.app')

@section('title', 'Dashboard | Barangay Information System')

@section('content')
    <div class="staff-overview"
        data-live-target="staff-dashboard"
        data-live-refresh="{{ route('staff.live-status', ['scope' => 'dashboard']) }}"
        data-live-signature="{{ \App\Support\LiveSignatures::staffDashboard() }}">
        <header class="overview-heading">
            <div>
                <h1>Barangay overview</h1>
                <p>A clear view of your community, services, and work awaiting review.</p>
            </div>
            <time class="overview-date" datetime="{{ today('Asia/Manila')->toDateString() }}">
                <span class="overview-date-icon"><i data-lucide="calendar-days" aria-hidden="true"></i></span>
                <span class="overview-date-copy"><small>Today</small><strong>{{ today('Asia/Manila')->format('l, F j, Y') }}</strong></span>
            </time>
        </header>

        <div class="overview-toolbar">
            <form method="GET" action="{{ route('residents.index') }}" class="overview-search" role="search">
                <i data-lucide="search" aria-hidden="true"></i>
                <input type="search" name="search" placeholder="Find a resident by name, address, or contact" aria-label="Search resident records" maxlength="255">
                <button type="submit">Search <i data-lucide="arrow-right" aria-hidden="true"></i></button>
            </form>
            <div class="overview-shortcuts">
                <x-pickup-pass-trigger as="link" />
                <a href="{{ route('certificates.create') }}"><i data-lucide="file-check-2" aria-hidden="true"></i> Issue certificate</a>
                <a href="{{ route('blotters.create') }}"><i data-lucide="notebook-pen" aria-hidden="true"></i> Record blotter</a>
                <a href="{{ route('advisories.index') }}"><i data-lucide="megaphone" aria-hidden="true"></i> Publish advisory</a>
            </div>
        </div>

        <section class="overview-attention" aria-labelledby="attention-title">
            <div class="overview-attention-intro">
                <span class="overview-attention-icon"><i data-lucide="inbox" aria-hidden="true"></i></span>
                <div><h2 id="attention-title">{{ $pendingServiceRequestCount + $pendingBlotterCount + $pendingIncidentReportCount > 0 ? 'Needs your attention' : 'You’re all caught up' }}</h2><p>{{ $pendingServiceRequestCount + $pendingBlotterCount + $pendingIncidentReportCount > 0 ? 'Start with the requests and cases waiting for staff action.' : 'There are no pending resident requests, incident reports, or blotter cases.' }}</p></div>
            </div>
            <div class="overview-attention-links">
                <a href="{{ route('service-requests.index', ['status' => 'Pending']) }}"><strong>{{ number_format($pendingServiceRequestCount) }}</strong><span>Pending requests</span><i data-lucide="arrow-up-right" aria-hidden="true"></i></a>
                <a href="{{ route('incident-reports.index', ['status' => 'Submitted']) }}"><strong>{{ number_format($pendingIncidentReportCount) }}</strong><span>New incident reports</span><i data-lucide="arrow-up-right" aria-hidden="true"></i></a>
                <a href="{{ route('blotters.index', ['status' => 'Pending']) }}"><strong>{{ number_format($pendingBlotterCount) }}</strong><span>Pending blotters</span><i data-lucide="arrow-up-right" aria-hidden="true"></i></a>
            </div>
        </section>

        <section class="overview-stats" aria-label="Barangay record totals">
            <x-dashboard-stat label="Total residents" :value="$residentCount" icon="users-round" :href="route('residents.index')" />
            <x-dashboard-stat label="Households" :value="$householdCount" icon="house" :href="route('households.index')" />
            <x-dashboard-stat label="Certificates" :value="$certificateCount" icon="files" :href="route('certificates.index')" />
            <x-dashboard-stat label="Barangay officials" :value="$officialCount" icon="badge-check" :href="route('officials.index')" />
        </section>

        @if (($civicSafety['live'] ?? false) || ($activeAdvisoryCount ?? 0) > 0)
            <section class="staff-safety-strip" aria-label="Live civic safety summary">
                <div class="staff-safety-metrics">
                    <span class="advisory-pill advisory-pill--{{ ($civicSafety['overall_level'] ?? 'ok') === 'danger' ? 'danger' : (($civicSafety['overall_level'] ?? 'ok') === 'warning' ? 'warning' : 'ok') }}">
                        {{ $civicSafety['overall_label'] ?? 'Civic Safety Monitor' }}
                    </span>
                    @if ($civicSafety['weather']['available'] ?? false)
                        <span class="staff-safety-chip">
                            <i data-lucide="thermometer" aria-hidden="true"></i>
                            <span>Heat Index: <strong>{{ number_format((float) $civicSafety['weather']['heat_index_c'], 1) }}°C</strong> ({{ $civicSafety['weather']['heat_category'] }})</span>
                        </span>
                    @endif
                    @if ($civicSafety['air_quality']['available'] ?? false)
                        <span class="staff-safety-chip">
                            <i data-lucide="wind" aria-hidden="true"></i>
                            <span>Taal Vog / Air: <strong>AQI {{ (int) $civicSafety['air_quality']['us_aqi'] }}</strong> ({{ $civicSafety['air_quality']['category'] }})</span>
                        </span>
                    @endif
                    <span class="staff-safety-chip">
                        <i data-lucide="megaphone" aria-hidden="true"></i>
                        <span><strong>{{ number_format($activeAdvisoryCount ?? 0) }}</strong> active {{ ($activeAdvisoryCount ?? 0) === 1 ? 'advisory' : 'advisories' }}</span>
                    </span>
                </div>
                <a href="{{ route('advisories.index') }}" class="button button-outline table-btn">Manage advisories <i data-lucide="arrow-right" aria-hidden="true"></i></a>
            </section>
        @endif

        <div class="overview-main-grid">
            <section class="overview-panel overview-chart-panel" aria-labelledby="certificate-activity-title">
                <div class="overview-panel-heading">
                    <div><h2 id="certificate-activity-title">Certificates issued</h2><p>Monthly volume for the last six months</p></div>
                    <span class="overview-panel-icon"><i data-lucide="chart-no-axes-combined" aria-hidden="true"></i></span>
                </div>
                <div class="overview-chart-summary">
                    <div><strong>{{ number_format($certificateActivity['total']) }}</strong><span>issued in this period</span></div>
                    <span class="overview-chart-current"><span></span> {{ number_format($certificateActivity['currentMonth']) }} this month</span>
                </div>
                <figure class="overview-chart" aria-labelledby="certificate-activity-title certificate-chart-caption">
                    <div class="overview-chart-axis" aria-hidden="true"><span>{{ number_format($certificateActivity['maximum']) }}</span><span>{{ number_format($certificateActivity['maximum'] / 2) }}</span><span>0</span></div>
                    <ol class="overview-chart-plot">
                        @foreach ($certificateActivity['months'] as $month)
                            <li class="overview-chart-column @if ($loop->last) overview-chart-column-current @endif" aria-label="{{ $month['fullLabel'] }}: {{ $month['count'] }} certificates issued">
                                <div class="overview-chart-bar-space" aria-hidden="true"><div class="overview-chart-bar" style="height: {{ $month['count'] / $certificateActivity['maximum'] * 100 }}%;"><span>{{ number_format($month['count']) }}</span></div></div>
                                <span class="overview-chart-month" aria-hidden="true">{{ $month['label'] }}</span>
                            </li>
                        @endforeach
                    </ol>
                    <figcaption id="certificate-chart-caption">{{ $certificateActivity['months'][0]['fullLabel'] }} – {{ $certificateActivity['months'][5]['fullLabel'] }}. {{ $certificateActivity['total'] === 0 ? 'No certificates issued in this period.' : 'Based on issuance dates, through today.' }}</figcaption>
                </figure>
                <a href="{{ route('certificates.index') }}" class="overview-panel-footer">Open certificate records <i data-lucide="arrow-right" aria-hidden="true"></i></a>
            </section>

            @php
                $actionableQueueCount = $pendingServiceRequestCount + $awaitingPaymentCount;
                $awaitingSlots = max(0, 4 - $pendingRequests->count());
                $visibleAwaiting = $awaitingPaymentRequests->take($awaitingSlots);
                $visibleQueueTotal = $pendingRequests->count() + $visibleAwaiting->count();
            @endphp
            <section class="overview-panel overview-queue" id="review-queue" aria-labelledby="review-queue-title">
                <div class="overview-panel-heading">
                    <div>
                        <h2 id="review-queue-title">Request review queue <span class="overview-count">{{ number_format($actionableQueueCount) }}</span></h2>
                        <p>Oldest pending requests appear first</p>
                    </div>
                    <span class="overview-panel-icon"><i data-lucide="clipboard-list" aria-hidden="true"></i></span>
                </div>
                <div class="overview-queue-summary" aria-label="Queue breakdown">
                    <a href="{{ route('service-requests.index', ['status' => 'Pending']) }}" class="overview-queue-pill overview-queue-pill-pending">
                        <span class="overview-queue-pill-dot" aria-hidden="true"></span>
                        <span>Pending</span>
                        <strong>{{ number_format($pendingServiceRequestCount) }}</strong>
                    </a>
                    <a href="{{ route('service-requests.index', ['status' => 'Awaiting Payment']) }}" class="overview-queue-pill overview-queue-pill-payment">
                        <span class="overview-queue-pill-dot" aria-hidden="true"></span>
                        <span>Awaiting payment</span>
                        <strong>{{ number_format($awaitingPaymentCount) }}</strong>
                    </a>
                </div>
                <div class="overview-queue-list">
                    @if ($pendingRequests->isEmpty() && $visibleAwaiting->isEmpty())
                        <div class="overview-empty">
                            <span><i data-lucide="badge-check" aria-hidden="true"></i></span>
                            <h3>No requests waiting</h3>
                            <p>All caught up. New resident submissions and payment updates appear here automatically.</p>
                        </div>
                    @else
                        @foreach ($pendingRequests as $serviceRequest)
                            @php
                                $queueFee = $serviceRequest->type === 'certificate'
                                    ? ((float) $serviceRequest->fee_amount > 0 ? '₱'.number_format((float) $serviceRequest->fee_amount, 2) : 'Free')
                                    : 'Free';
                                $queueSnippet = $serviceRequest->type === 'certificate'
                                    ? $serviceRequest->purpose
                                    : $serviceRequest->incident;
                            @endphp
                            <a class="overview-queue-item" href="{{ route('service-requests.show', $serviceRequest) }}">
                                <span class="overview-list-icon @if ($serviceRequest->type === 'blotter') overview-list-icon-amber @endif"><i data-lucide="{{ $serviceRequest->type === 'certificate' ? 'files' : 'notebook-pen' }}" aria-hidden="true"></i></span>
                                <span class="overview-queue-copy">
                                    <span class="overview-queue-title-row">
                                        <strong>{{ $serviceRequest->type === 'certificate' ? $serviceRequest->certificate_type : 'Blotter report' }}</strong>
                                        <span class="overview-queue-fee">{{ $queueFee }}</span>
                                    </span>
                                    <span class="overview-queue-resident">{{ $serviceRequest->resident?->full_name ?? 'Resident record unavailable' }}@if ($queueSnippet) · {{ \Illuminate\Support\Str::limit($queueSnippet, 44) }}@endif</span>
                                    <small>#{{ str_pad($serviceRequest->id, 5, '0', STR_PAD_LEFT) }} · {{ $serviceRequest->created_at->timezone('Asia/Manila')->format('M j, Y') }} · {{ $serviceRequest->created_at->diffForHumans() }}</small>
                                </span>
                                <span class="overview-queue-cta">Review <i data-lucide="chevron-right" aria-hidden="true"></i></span>
                            </a>
                        @endforeach

                        @if ($visibleAwaiting->isNotEmpty())
                            @if ($pendingRequests->isNotEmpty())
                                <div class="overview-queue-divider">Awaiting payment</div>
                            @endif
                            @foreach ($visibleAwaiting as $serviceRequest)
                                @php
                                    $paymentProvider = $serviceRequest->latestPayment?->provider;
                                    $paymentStatus = $serviceRequest->latestPayment?->status;
                                    $isPendingCash = $paymentProvider === \App\Models\Payment::PROVIDER_CASH && $paymentStatus === \App\Models\Payment::STATUS_PENDING;
                                    $isPendingOnline = ($serviceRequest->latestPayment?->isOnline() ?? false) && $paymentStatus === \App\Models\Payment::STATUS_PENDING;
                                    $onlineLabel = $serviceRequest->latestPayment?->providerLabel() ?? 'Online';
                                @endphp
                                <a class="overview-queue-item overview-queue-item-payment" href="{{ route('service-requests.show', $serviceRequest) }}">
                                    <span class="overview-list-icon @if ($isPendingCash) overview-list-icon-amber @else overview-list-icon-info @endif"><i data-lucide="{{ $isPendingCash ? 'landmark' : 'qr-code' }}" aria-hidden="true"></i></span>
                                    <span class="overview-queue-copy">
                                        <span class="overview-queue-title-row">
                                            <strong>{{ $serviceRequest->certificate_type }}</strong>
                                            <span class="overview-queue-fee">₱{{ number_format((float) $serviceRequest->fee_amount, 2) }}</span>
                                        </span>
                                        <span class="overview-queue-resident">{{ $serviceRequest->resident?->full_name ?? 'Resident record unavailable' }}</span>
                                        <small>#{{ str_pad($serviceRequest->id, 5, '0', STR_PAD_LEFT) }} · {{ $isPendingCash ? 'Cash selected — ready to record OR' : ($isPendingOnline ? $onlineLabel.' checkout pending' : 'Waiting for resident payment') }}</small>
                                    </span>
                                    <span class="overview-queue-cta @if ($isPendingCash) overview-queue-cta-amber @else overview-queue-cta-info @endif">{{ $isPendingCash ? 'Record OR' : 'View' }} <i data-lucide="chevron-right" aria-hidden="true"></i></span>
                                </a>
                            @endforeach
                        @endif

                        @if ($visibleQueueTotal < 4)
                            <div class="overview-queue-live-note" role="status">
                                <span class="overview-live-dot" aria-hidden="true"></span>
                                <span>Live queue — new submissions and online payment confirmations appear automatically.</span>
                            </div>
                        @endif
                    @endif
                </div>
                <a href="{{ route('service-requests.index', ['status' => $pendingServiceRequestCount > 0 ? 'Pending' : ($awaitingPaymentCount > 0 ? 'Awaiting Payment' : 'Pending')]) }}" class="overview-panel-footer">{{ $pendingServiceRequestCount > 0 ? 'View pending requests' : 'Open resident requests' }} <i data-lucide="arrow-right" aria-hidden="true"></i></a>
            </section>
        </div>

        <div class="overview-secondary-grid">
            <section class="overview-panel" aria-labelledby="request-status-title">
                <div class="overview-panel-heading"><div><h2 id="request-status-title">Resident requests</h2><p>All submissions, by current status</p></div></div>
                <div class="overview-request-total"><strong>{{ number_format($totalServiceRequestCount) }}</strong><span>total requests</span></div>
                <div class="overview-status-meter" aria-hidden="true">
                    @foreach ($requestCounts as $status => $count)
                        <span class="overview-status-{{ \Illuminate\Support\Str::slug($status) }}" style="width: {{ $totalServiceRequestCount > 0 ? $count / $totalServiceRequestCount * 100 : 0 }}%;"></span>
                    @endforeach
                </div>
                <ul class="overview-status-list">
                    @foreach ($requestCounts as $status => $count)
                        <li><a href="{{ route('service-requests.index', ['status' => $status]) }}"><span class="overview-status-dot overview-status-{{ \Illuminate\Support\Str::slug($status) }}" aria-hidden="true"></span><span>{{ $status }}</span><strong>{{ number_format($count) }}</strong><i data-lucide="chevron-right" aria-hidden="true"></i></a></li>
                    @endforeach
                </ul>
            </section>

            <section class="overview-panel overview-recent" aria-labelledby="recent-certificates-title">
                <div class="overview-panel-heading"><div><h2 id="recent-certificates-title">Recently issued certificates</h2></div></div>
                <div class="overview-record-list">
                    @forelse ($recentCertificates as $certificate)
                        <a href="{{ route('certificates.show', $certificate) }}" class="overview-record-item">
                            <span><strong>{{ $certificate->resident?->full_name ?? 'Resident record unavailable' }}</strong><span>{{ $certificate->certificate_type }}</span><small>Issued {{ $certificate->date_issued->format('M j, Y') }}</small></span><i data-lucide="arrow-up-right" aria-hidden="true"></i>
                        </a>
                    @empty
                        <div class="overview-empty overview-empty-small"><span><i data-lucide="files" aria-hidden="true"></i></span><p>No certificates issued yet.</p><a href="{{ route('certificates.create') }}">Issue a certificate <i data-lucide="arrow-right" aria-hidden="true"></i></a></div>
                    @endforelse
                </div>
                <a href="{{ route('certificates.index') }}" class="overview-panel-footer">View certificates <i data-lucide="arrow-right" aria-hidden="true"></i></a>
            </section>

            <section class="overview-panel overview-recent" aria-labelledby="recent-blotters-title">
                <div class="overview-panel-heading"><div><h2 id="recent-blotters-title">Recent blotter cases</h2></div></div>
                <div class="overview-record-list">
                    @forelse ($recentBlotters as $blotter)
                        <a href="{{ route('blotters.show', $blotter) }}" class="overview-record-item">
                            <span><strong>{{ $blotter->complainant }}</strong><span>Respondent: {{ $blotter->respondent }}</span><small>{{ $blotter->incident_date->format('M j, Y') }} <span class="overview-case-status overview-case-{{ strtolower($blotter->status) }}">{{ $blotter->statusLabel() }}</span></small></span><i data-lucide="arrow-up-right" aria-hidden="true"></i>
                        </a>
                    @empty
                        <div class="overview-empty overview-empty-small"><span><i data-lucide="notebook-pen" aria-hidden="true"></i></span><p>No blotter records yet.</p><a href="{{ route('blotters.create') }}">Record a blotter <i data-lucide="arrow-right" aria-hidden="true"></i></a></div>
                    @endforelse
                </div>
                <a href="{{ route('blotters.index') }}" class="overview-panel-footer">View all {{ number_format($totalBlotterCount) }} cases <i data-lucide="arrow-right" aria-hidden="true"></i></a>
            </section>
        </div>

        <section class="overview-panel overview-residents" aria-labelledby="recent-residents-title">
            <div class="overview-panel-heading"><div><h2 id="recent-residents-title">Newly registered residents</h2></div><a href="{{ route('residents.index') }}" class="overview-text-link">View directory <i data-lucide="arrow-right" aria-hidden="true"></i></a></div>
            <div class="overview-resident-list">
                @forelse ($recentResidents as $resident)
                    <a href="{{ route('residents.show', $resident) }}" class="overview-resident-item"><span class="overview-list-icon"><i data-lucide="user-round" aria-hidden="true"></i></span><span><strong>{{ $resident->full_name }}</strong><small>{{ $resident->household?->household_number ?? 'No household assigned' }}</small></span><i data-lucide="chevron-right" aria-hidden="true"></i></a>
                @empty
                    <p class="overview-empty-inline">No resident records yet. Add a resident to start building the directory.</p>
                @endforelse
            </div>
        </section>
        <footer class="overview-footer"><span>Barangay Information System</span><span>Records and totals as of {{ now('Asia/Manila')->format('M j, Y · g:i A') }} (Philippine time)</span></footer>
    </div>
@endsection
