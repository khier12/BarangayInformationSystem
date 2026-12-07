@extends('layouts.app')

@section('title')
    Certificates | Barangay Information System
@endsection

@section('breadcrumb')
    <span>Workspace</span>
    <i data-lucide="chevron-right"></i>
    <strong>Certificates</strong>
@endsection

@section('content')
    <x-workspace.page-header title="Certificates" description="Issue and print official barangay documents for registered residents." icon="files">
        <x-slot:actions>
            <div class="staff-header-actions">
                <x-pickup-pass-trigger />
                <a href="{{ route('certificates.create') }}" class="button button-primary" data-record-dialog-trigger aria-haspopup="dialog" aria-controls="certificate-create-dialog"><i data-lucide="file-plus" aria-hidden="true"></i> Issue certificate</a>
            </div>
        </x-slot:actions>
    </x-workspace.page-header>

    <!-- Search & Filters -->
    <div class="search-filter-card">
        <form method="GET" action="{{ route('certificates.index') }}" class="search-filter-form">
            <div class="search-input-group">
                <i data-lucide="search" class="search-icon" aria-hidden="true"></i>
                <input type="search" name="search" value="{{ request('search') }}" placeholder="Search name, REQ-2026-0015, CERT-0021, receipt #, or scan QR..." aria-label="Search certificates by resident, request reference, control number, or receipt">
            </div>
            
            <select name="type" class="search-select" aria-label="Filter by certificate type">
                <option value="">All Document Types</option>
                <option value="Barangay Clearance" {{ request('type') == 'Barangay Clearance' ? 'selected' : '' }}>Barangay Clearance</option>
                <option value="Certificate of Residency" {{ request('type') == 'Certificate of Residency' ? 'selected' : '' }}>Certificate of Residency</option>
                <option value="Certificate of Indigency" {{ request('type') == 'Certificate of Indigency' ? 'selected' : '' }}>Certificate of Indigency</option>
                <option value="Business Clearance" {{ request('type') == 'Business Clearance' ? 'selected' : '' }}>Business Clearance</option>
            </select>

            <button type="submit" class="search-button-primary">
                <i data-lucide="search" aria-hidden="true"></i>
                <span>Filter</span>
            </button>
            @if(request('search') || request('type'))
                <a href="{{ route('certificates.index') }}" class="search-button-reset">
                    <i data-lucide="rotate-ccw" aria-hidden="true"></i>
                    <span>Reset</span>
                </a>
            @endif
        </form>
    </div>

    <div data-live-target="staff-certificates"
        data-live-refresh="{{ route('staff.live-status', ['scope' => 'certificates']) }}"
        data-live-signature="{{ \App\Support\LiveSignatures::staffCertificates() }}">
    <!-- Data Table -->
    <x-workspace.table-scroll label="Certificate records">
        <table class="workspace-table">
            <thead>
                <tr>
                    <th>Control #</th>
                    <th>Resident Name</th>
                    <th>Document Type</th>
                    <th>Purpose</th>
                    <th>Date Issued</th>
                    <th>Release Status</th>
                    <th class="table-cell-right">Actions</th>
                </tr>
            </thead>
            <tbody>
                @forelse ($certificates as $cert)
                    <tr>
                        <td>
                            <strong>#{{ $cert->controlNumber() }}</strong>
                            <div class="cert-ref-sub">
                                @if ($cert->serviceRequest)
                                    <a href="{{ route('service-requests.show', $cert->serviceRequest) }}" class="cert-ref-badge">{{ $cert->serviceRequest->referenceCode() }}</a>
                                    @if ($cert->serviceRequest->latestPayment)
                                        <span>{{ $cert->serviceRequest->latestPayment->provider === \App\Models\Payment::PROVIDER_CASH ? 'Cash' : 'PayPal' }}@if ($cert->serviceRequest->latestPayment->receipt_number) · {{ $cert->serviceRequest->latestPayment->receipt_number }}@endif</span>
                                    @endif
                                @else
                                    <span class="cert-ref-badge cert-ref-badge-muted">Walk-in</span>
                                @endif
                            </div>
                        </td>
                        <td>
                            @if($cert->resident)
                                <a href="{{ route('residents.show', [$cert->resident]) }}" class="table-primary-link">
                                    {{ $cert->resident->full_name }}
                                </a>
                            @else
                                <span class="table-muted-soft">Resident record unavailable</span>
                            @endif
                        </td>
                        <td>
                            <x-record-tag>{{ $cert->certificate_type }}</x-record-tag>
                        </td>
                        <td class="table-muted">
                            {{ $cert->purpose }}
                        </td>
                        <td class="table-muted">
                            {{ $cert->date_issued ? $cert->date_issued->format('M d, Y') : '-' }}
                        </td>
                        <td>
                            @if ($cert->isReleased())
                                <span class="cert-status-pill cert-status-released">Released</span>
                                <div class="cert-ref-sub">
                                    <span>{{ $cert->released_at->timezone('Asia/Manila')->format('M j · g:i A') }}</span>
                                    @if ($cert->print_count > 0)
                                        <span>· Printed {{ $cert->print_count }}×</span>
                                    @endif
                                </div>
                            @else
                                <span class="cert-status-pill cert-status-pending">For Pickup</span>
                                <div class="cert-ref-sub">
                                    <span>{{ $cert->print_count > 0 ? 'Printed '.$cert->print_count.'×' : 'Not printed' }}</span>
                                </div>
                            @endif
                        </td>
                        <td class="table-cell-right">
                            <div class="table-row-actions">
                                <a href="{{ route('certificates.show', [$cert]) }}" class="table-btn">
                                    <i data-lucide="printer" aria-hidden="true"></i> View &amp; Print
                                </a>
                                <form method="POST" action="{{ route('certificates.destroy', [$cert]) }}" onsubmit="return confirm('Are you sure you want to delete this certificate record?');" data-confirm-title="Delete certificate record?" data-confirm-message="Delete the certificate record for {{ $cert->certificate_type }} #{{ $cert->getKey() }}?" data-confirm-label="Delete certificate record">
                                    @csrf
                                    @method('DELETE')
                                    <button type="submit" class="record-delete">
                                        Delete
                                    </button>
                                </form>
                            </div>
                        </td>
                    </tr>
                @empty
                    <tr>
                        <td colspan="7" class="table-empty-cell">
                            No certificates issued yet.
                        </td>
                    </tr>
                @endforelse
            </tbody>
        </table>
    </x-workspace.table-scroll>

    <div class="table-pagination">
        {{ $certificates->links() }}
    </div>
    </div>

    <x-record-dialog id="certificate-create-dialog" title="Issue certificate" description="Create a document for a registered resident." icon="files" :open-on-load="$errors->any() && old('_record_form') === 'certificates.create'">
        <x-certificates.create-form :residents="$residents" :certificate-fees="$certificateFees" :selected-resident-id="$selectedResidentId" :modal="true" />
    </x-record-dialog>
@endsection
