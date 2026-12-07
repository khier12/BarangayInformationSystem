@extends('layouts.app')

@section('title', 'Resident Requests | Barangay Information System')

@section('breadcrumb')
    <span>Staff workspace</span><i data-lucide="chevron-right" aria-hidden="true"></i><strong>Resident requests</strong>
@endsection

@section('content')
    <div class="staff-requests-page"
        data-live-target="staff-requests-list"
        data-live-refresh="{{ route('service-requests.live-status.index') }}"
        data-live-signature="{{ $liveSignature }}">
        <x-workspace.page-header title="Resident requests" description="Review document requests and blotter reports submitted by residents." icon="inbox">
            <x-slot:actions>
                <button type="button" class="button button-outline" data-pickup-pass-trigger aria-haspopup="dialog" aria-controls="pickup-pass-dialog">
                    <i data-lucide="qr-code" aria-hidden="true"></i> Verify pickup pass
                </button>
            </x-slot:actions>
        </x-workspace.page-header>

        <nav class="staff-request-statuses" aria-label="Filter resident requests by status">
            @foreach ($statusCounts as $requestStatus => $count)
                <a href="{{ route('service-requests.index', ['status' => $requestStatus]) }}"
                    class="staff-request-status staff-request-status-{{ \Illuminate\Support\Str::slug($requestStatus) }}"
                    @if ($search === '' && $status === $requestStatus) aria-current="page" @endif>
                    <span class="staff-request-status-icon"><i data-lucide="{{ $requestStatus === 'Pending' ? 'clock' : ($requestStatus === 'Awaiting Payment' ? 'qr-code' : ($requestStatus === 'Completed' ? 'badge-check' : 'x')) }}" aria-hidden="true"></i></span>
                    <span class="staff-request-status-label">{{ $requestStatus }}</span>
                    <strong>{{ number_format($count) }}</strong>
                </a>
            @endforeach
        </nav>

        <div class="search-filter-card" style="margin-bottom: 1rem;">
            <form method="GET" action="{{ route('service-requests.index') }}" class="search-filter-form">
                <div class="search-input-group">
                    <i data-lucide="search" class="search-icon" aria-hidden="true"></i>
                    <input type="search" name="search" value="{{ $search }}" placeholder="Search REQ-2026-0015, #CERT-0021, receipt #, resident name, or scan QR..." aria-label="Search resident requests">
                </div>
                <button type="submit" class="search-button-primary">
                    <i data-lucide="search" aria-hidden="true"></i>
                    <span>Search</span>
                </button>
                @if ($search !== '')
                    <a href="{{ route('service-requests.index', ['status' => $status]) }}" class="search-button-reset">
                        <i data-lucide="rotate-ccw" aria-hidden="true"></i>
                        <span>Reset</span>
                    </a>
                @endif
            </form>
        </div>

        <section class="staff-requests-panel" aria-label="{{ $search !== '' ? 'Matching' : $status }} resident requests">
            <div class="staff-requests-panel-heading">
                <div>
                    <h2>{{ $search !== '' ? 'Search results for "'.$search.'"' : $status.' requests' }}</h2>
                    @if ($requests->isNotEmpty())
                        <p>{{ $search !== '' ? 'Showing matches across all request statuses' : 'Most recently submitted first' }}</p>
                    @endif
                </div>
            </div>

            @if ($requests->isEmpty())
                <div class="staff-requests-empty">
                    <span class="staff-requests-empty-icon"><i data-lucide="{{ $status === 'Pending' ? 'badge-check' : 'inbox' }}" aria-hidden="true"></i></span>
                    @if ($requests->total() > 0)
                        <h3>No requests on this page</h3>
                        <p>Go back to the first page to see {{ strtolower($status) }} requests.</p>
                        <a href="{{ route('service-requests.index', ['status' => $status]) }}" class="staff-requests-empty-link">Back to first page <i data-lucide="arrow-right" aria-hidden="true"></i></a>
                    @elseif ($status === 'Pending')
                        <h3>No requests waiting for review</h3>
                        <p>New requests from residents will appear here when they are submitted.</p>
                    @else
                        <h3>No {{ strtolower($status) }} requests yet</h3>
                        <p>Requests will appear here when they reach this stage.</p>
                    @endif
                </div>
            @else
                <x-workspace.table-scroll label="Resident requests" :surface="false">
                    <table class="workspace-table staff-requests-table">
                        <thead>
                            <tr>
                                <th scope="col">Reference</th>
                                <th scope="col">Resident</th>
                                <th scope="col">Request</th>
                                <th scope="col">Submitted</th>
                                <th scope="col">Action</th>
                            </tr>
                        </thead>
                        <tbody>
                            @foreach ($requests as $serviceRequest)
                                <tr>
                                    <td class="staff-request-reference">
                                        <div>{{ $serviceRequest->referenceCode() }}</div>
                                        @if ($serviceRequest->certificate)
                                            <div class="cert-ref-sub">
                                                <a href="{{ route('certificates.show', $serviceRequest->certificate) }}" class="cert-ref-badge" style="text-decoration: none;">#{{ $serviceRequest->certificate->controlNumber() }}</a>
                                                <span class="cert-status-pill {{ $serviceRequest->certificate->isReleased() ? 'cert-status-released' : 'cert-status-pending' }}">{{ $serviceRequest->certificate->isReleased() ? 'Released' : 'For Pickup' }}</span>
                                            </div>
                                        @elseif ($serviceRequest->blotter)
                                            <div class="cert-ref-sub">
                                                <a href="{{ route('blotters.show', $serviceRequest->blotter) }}" class="cert-ref-badge" style="text-decoration: none;">Case #{{ $serviceRequest->blotter->id }}</a>
                                                <x-blotter-status :status="$serviceRequest->blotter->status" />
                                            </div>
                                        @endif
                                    </td>
                                    <td class="staff-request-resident">{{ $serviceRequest->resident?->full_name ?? 'Resident record unavailable' }}</td>
                                    <td class="staff-request-document">
                                        <span class="staff-request-document-icon"><i data-lucide="{{ $serviceRequest->type === 'certificate' ? 'files' : 'notebook-pen' }}" aria-hidden="true"></i></span>
                                        <span>{{ $serviceRequest->type === 'certificate' ? $serviceRequest->certificate_type : 'Blotter report' }}</span>
                                    </td>
                                    <td class="staff-request-submitted"><time datetime="{{ $serviceRequest->created_at->toIso8601String() }}">{{ $serviceRequest->created_at->timezone('Asia/Manila')->format('M j, Y') }}</time></td>
                                    <td class="staff-request-action"><a href="{{ route('service-requests.show', $serviceRequest) }}" class="staff-request-open">{{ $status === 'Pending' ? 'Review' : 'View details' }} <i data-lucide="arrow-right" aria-hidden="true"></i></a></td>
                                </tr>
                            @endforeach
                        </tbody>
                    </table>
                </x-workspace.table-scroll>
            @endif
        </section>

        @if ($requests->hasPages())
            <div class="staff-requests-pagination">{{ $requests->links() }}</div>
        @endif
    </div>
@endsection
