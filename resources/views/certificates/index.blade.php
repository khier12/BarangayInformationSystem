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
                <button type="button" class="button button-outline" data-pickup-pass-trigger aria-haspopup="dialog" aria-controls="pickup-pass-dialog">
                    <i data-lucide="qr-code" aria-hidden="true"></i> Verify pickup pass
                </button>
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
        <table class="workspace-table" style="width: 100%; border-collapse: collapse; font-size: 13px;">
            <thead>
                <tr style="background: var(--canvas); border-bottom: 1px solid var(--line); text-align: left; color: var(--muted);">
                    <th style="padding: 14px 16px;">Control #</th>
                    <th style="padding: 14px 16px;">Resident Name</th>
                    <th style="padding: 14px 16px;">Document Type</th>
                    <th style="padding: 14px 16px;">Purpose</th>
                    <th style="padding: 14px 16px;">Date Issued</th>
                    <th style="padding: 14px 16px;">Release Status</th>
                    <th style="padding: 14px 16px; text-align: right;">Actions</th>
                </tr>
            </thead>
            <tbody>
                @forelse ($certificates as $cert)
                    <tr style="border-bottom: 1px solid var(--line);">
                        <td style="padding: 14px 16px; font-weight: 700; color: var(--ink);">
                            <div>#{{ $cert->controlNumber() }}</div>
                            <div class="cert-ref-sub">
                                @if ($cert->serviceRequest)
                                    <a href="{{ route('service-requests.show', $cert->serviceRequest) }}" class="cert-ref-badge" style="text-decoration: none;">{{ $cert->serviceRequest->referenceCode() }}</a>
                                    @if ($cert->serviceRequest->latestPayment)
                                        <span>{{ $cert->serviceRequest->latestPayment->provider === \App\Models\Payment::PROVIDER_CASH ? 'Cash' : 'PayPal' }}@if ($cert->serviceRequest->latestPayment->receipt_number) · {{ $cert->serviceRequest->latestPayment->receipt_number }}@endif</span>
                                    @endif
                                @else
                                    <span class="cert-ref-badge cert-ref-badge-muted">Walk-in</span>
                                @endif
                            </div>
                        </td>
                        <td style="padding: 14px 16px; font-weight: 600;">
                            @if($cert->resident)
                                <a href="{{ route('residents.show', [$cert->resident]) }}" style="color: inherit; text-decoration: underline;">
                                    {{ $cert->resident->full_name }}
                                </a>
                            @else
                                <span style="color: var(--muted-soft);">Resident record unavailable</span>
                            @endif
                        </td>
                        <td style="padding: 14px 16px;">
                            <span style="display: inline-block; padding: 4px 10px; border-radius: 4px; font-size: 11px; font-weight: 600;
                                @if($cert->certificate_type == 'Barangay Clearance') background: var(--success-soft); color: var(--success);
                                @elseif($cert->certificate_type == 'Certificate of Residency') background: var(--info-soft); color: var(--info);
                                @elseif($cert->certificate_type == 'Certificate of Indigency') background: var(--warning-soft); color: var(--warning);
                                @else background: var(--canvas); color: var(--muted); @endif">
                                {{ $cert->certificate_type }}
                            </span>
                        </td>
                        <td style="padding: 14px 16px; color: var(--muted);">
                            {{ $cert->purpose }}
                        </td>
                        <td style="padding: 14px 16px; color: var(--muted);">
                            {{ $cert->date_issued ? $cert->date_issued->format('M d, Y') : '-' }}
                        </td>
                        <td style="padding: 14px 16px;">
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
                        <td style="padding: 14px 16px; text-align: right;">
                            <div style="display: inline-flex; gap: 8px;">
                                <a href="{{ route('certificates.show', [$cert]) }}" style="color: var(--accent); text-decoration: none; font-size: 12px; font-weight: 600; padding: 4px 10px; border: 1px solid var(--line-strong); border-radius: 4px; display: inline-flex; align-items: center; gap: 4px;">
                                    <i data-lucide="printer" style="width: 12px; height: 12px;"></i> View & Print
                                </a>
                                <form method="POST" action="{{ route('certificates.destroy', [$cert]) }}" onsubmit="return confirm('Are you sure you want to delete this certificate record?');" data-confirm-title="Delete certificate record?" data-confirm-message="Delete the certificate record for {{ $cert->certificate_type }} #{{ $cert->getKey() }}?" data-confirm-label="Delete certificate record" style="display: inline;">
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
                        <td colspan="7" style="text-align: center; padding: 40px; color: var(--muted-soft);">
                            No certificates issued yet.
                        </td>
                    </tr>
                @endforelse
            </tbody>
        </table>
    </x-workspace.table-scroll>

    <div style="margin-top: 20px;">
        {{ $certificates->links() }}
    </div>
    </div>

    <x-record-dialog id="certificate-create-dialog" title="Issue certificate" description="Create a document for a registered resident." icon="files" :open-on-load="$errors->any() && old('_record_form') === 'certificates.create'">
        <x-certificates.create-form :residents="$residents" :certificate-fees="$certificateFees" :selected-resident-id="$selectedResidentId" :modal="true" />
    </x-record-dialog>
@endsection
