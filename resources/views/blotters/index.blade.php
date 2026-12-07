@extends('layouts.app')

@section('title')
    Blotter Records | Barangay Information System
@endsection

@section('breadcrumb')
    <span>Workspace</span>
    <i data-lucide="chevron-right"></i>
    <strong>Blotter Records</strong>
@endsection

@section('content')
    <x-workspace.page-header title="Blotter records" description="Manage community disputes, complaints, and hearing records." icon="notebook-pen">
        <x-slot:actions>
            <a href="{{ route('blotters.create') }}" class="button button-primary" data-record-dialog-trigger aria-haspopup="dialog" aria-controls="blotter-create-dialog"><i data-lucide="plus" aria-hidden="true"></i> Record blotter</a>
        </x-slot:actions>
    </x-workspace.page-header>

    <!-- Search & Filters -->
    <div class="search-filter-card">
        <form method="GET" action="{{ route('blotters.index') }}" class="search-filter-form">
            <div class="search-input-group">
                <i data-lucide="search" class="search-icon" aria-hidden="true"></i>
                <input type="search" name="search" value="{{ request('search') }}" placeholder="Search complainant, respondent, or incident..." aria-label="Search blotter records">
            </div>
            
                    <select name="status" class="search-select" aria-label="Filter by case status">
                        <option value="">All Statuses</option>
                        @foreach (\App\Models\Blotter::STATUSES as $status)
                            <option value="{{ $status }}" @selected(request('status') === $status)>{{ $status === \App\Models\Blotter::STATUS_MEDIATION ? 'Under Mediation' : $status }}</option>
                        @endforeach
            </select>

            <button type="submit" class="search-button-primary">
                <i data-lucide="search" aria-hidden="true"></i>
                <span>Filter</span>
            </button>
            @if(request('search') || request('status'))
                <a href="{{ route('blotters.index') }}" class="search-button-reset">
                    <i data-lucide="rotate-ccw" aria-hidden="true"></i>
                    <span>Reset</span>
                </a>
            @endif
        </form>
    </div>

    <div data-live-target="staff-blotters"
        data-live-refresh="{{ route('staff.live-status', ['scope' => 'blotters']) }}"
        data-live-signature="{{ \App\Support\LiveSignatures::staffBlotters() }}">
    <!-- Data Table -->
    <x-workspace.table-scroll label="Blotter records">
        <table class="workspace-table">
            <thead>
                <tr>
                    <th>Case #</th>
                    <th>Complainant</th>
                    <th>Respondent</th>
                    <th>Incident Details</th>
                    <th>Date</th>
                    <th>Status</th>
                    <th class="table-cell-right">Actions</th>
                </tr>
            </thead>
            <tbody>
                @forelse ($blotters as $blotter)
                    <tr>
                        <td><strong>#{{ $blotter->id }}</strong></td>
                        <td><strong>{{ $blotter->complainant }}</strong></td>
                        <td>{{ $blotter->respondent }}</td>
                        <td class="table-cell-truncate table-muted" title="{{ $blotter->incident }}">
                            {{ $blotter->incident }}
                        </td>
                        <td class="table-muted">
                            {{ $blotter->incident_date ? $blotter->incident_date->format('M d, Y') : '-' }}
                        </td>
                        <td>
                            <x-blotter-status :status="$blotter->status" />
                        </td>
                        <td class="table-cell-right">
                            <div class="table-row-actions">
                                <a href="{{ route('blotters.show', [$blotter]) }}" class="table-btn">
                                    View
                                </a>
                                <a href="{{ route('blotters.edit', [$blotter]) }}" class="table-btn" data-record-dialog-trigger aria-haspopup="dialog" aria-controls="blotter-edit-dialog-{{ $blotter->getKey() }}">
                                    Edit
                                </a>
                                <form method="POST" action="{{ route('blotters.destroy', [$blotter]) }}" onsubmit="return confirm('Are you sure you want to delete this blotter record?');" data-confirm-title="Delete blotter record?" data-confirm-message="Delete the blotter record for Case #{{ $blotter->getKey() }}?" data-confirm-label="Delete blotter record">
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
                            No blotter records found.
                        </td>
                    </tr>
                @endforelse
            </tbody>
        </table>
    </x-workspace.table-scroll>

    <div class="table-pagination">
        {{ $blotters->links() }}
    </div>

    @foreach ($blotters as $blotter)
        <x-record-dialog :id="'blotter-edit-dialog-'.$blotter->getKey()" title="Edit blotter record" :description="'Case #'.$blotter->getKey().' — '.$blotter->complainant" icon="notebook-pen" :open-on-load="$errors->any() && old('_record_form') === 'blotters.edit.'.$blotter->getKey()">
            <x-blotters.edit-form :blotter="$blotter" :modal="true" />
        </x-record-dialog>
    @endforeach
    </div>

    <x-record-dialog id="blotter-create-dialog" title="Record blotter" description="New cases start as Pending." icon="notebook-pen" :open-on-load="$errors->any() && old('_record_form') === 'blotters.create'">
        <x-blotters.create-form :modal="true" />
    </x-record-dialog>
@endsection
