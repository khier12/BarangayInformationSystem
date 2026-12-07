@extends('layouts.app')

@section('title')
    Barangay Officials | Barangay Information System
@endsection

@section('breadcrumb')
    <span>Workspace</span>
    <i data-lucide="chevron-right"></i>
    <strong>Barangay Officials</strong>
@endsection

@section('content')
    <x-workspace.page-header title="Barangay Officials" description="Manage elective and appointed community leaders, roles, and service terms." icon="badge-check">
        <x-slot:actions>
            <a href="{{ route('officials.create') }}" class="button button-primary" data-record-dialog-trigger aria-haspopup="dialog" aria-controls="official-create-dialog"><i data-lucide="user-plus" aria-hidden="true"></i> Add official</a>
        </x-slot:actions>
    </x-workspace.page-header>

    <!-- Search & Filters -->
    <div class="search-filter-card">
        <form method="GET" action="{{ route('officials.index') }}" class="search-filter-form">
            <div class="search-input-group">
                <i data-lucide="search" class="search-icon" aria-hidden="true"></i>
                <input type="search" name="search" value="{{ request('search') }}" placeholder="Search by name, position, or contact..." aria-label="Search officials">
            </div>
            
            <select name="position" class="search-select" aria-label="Filter by official position">
                <option value="">All Positions</option>
                <option value="Barangay Captain" {{ request('position') == 'Barangay Captain' ? 'selected' : '' }}>Barangay Captain</option>
                <option value="Barangay Kagawad" {{ request('position') == 'Barangay Kagawad' ? 'selected' : '' }}>Barangay Kagawad</option>
                <option value="SK Chairman" {{ request('position') == 'SK Chairman' ? 'selected' : '' }}>SK Chairman</option>
                <option value="Barangay Secretary" {{ request('position') == 'Barangay Secretary' ? 'selected' : '' }}>Barangay Secretary</option>
                <option value="Barangay Treasurer" {{ request('position') == 'Barangay Treasurer' ? 'selected' : '' }}>Barangay Treasurer</option>
            </select>

            <button type="submit" class="search-button-primary">
                <i data-lucide="search" aria-hidden="true"></i>
                <span>Filter</span>
            </button>
            @if(request('search') || request('position'))
                <a href="{{ route('officials.index') }}" class="search-button-reset">
                    <i data-lucide="rotate-ccw" aria-hidden="true"></i>
                    <span>Reset</span>
                </a>
            @endif
        </form>
    </div>

    <!-- Data Table -->
    <x-workspace.table-scroll label="Barangay officials">
        <table class="workspace-table">
            <thead>
                <tr>
                    <th>Official Name</th>
                    <th>Position</th>
                    <th>Contact Number</th>
                    <th>Term of Office</th>
                    <th class="table-cell-right">Actions</th>
                </tr>
            </thead>
            <tbody>
                @forelse ($officials as $official)
                    <tr>
                        <td><strong>{{ $official->name }}</strong></td>
                        <td>
                            <x-record-tag :tone="str_contains(strtolower($official->position), 'captain') || str_contains(strtolower($official->position), 'punong') ? 'accent' : 'neutral'">
                                {{ $official->position }}
                            </x-record-tag>
                        </td>
                        <td class="table-muted">
                            {{ $official->contact_number ?: 'Not provided' }}
                        </td>
                        <td class="table-muted">
                            @if($official->term_start && $official->term_end)
                                {{ $official->term_start->format('M Y') }} – {{ $official->term_end->format('M Y') }}
                            @elseif($official->term_start)
                                Since {{ $official->term_start->format('M Y') }}
                            @else
                                <span class="table-muted-soft">Active</span>
                            @endif
                        </td>
                        <td class="table-cell-right">
                            <div class="table-row-actions">
                                <a href="{{ route('officials.edit', [$official]) }}" class="table-btn" data-record-dialog-trigger aria-haspopup="dialog" aria-controls="official-edit-dialog-{{ $official->getKey() }}">
                                    Edit
                                </a>
                                <form method="POST" action="{{ route('officials.destroy', [$official]) }}" onsubmit="return confirm('Are you sure you want to remove this official?');" data-confirm-title="Delete official?" data-confirm-message="Delete the official record for {{ $official->name }}?" data-confirm-label="Delete official">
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
                        <td colspan="5" class="table-empty-cell">
                            No barangay officials registered yet.
                        </td>
                    </tr>
                @endforelse
            </tbody>
        </table>
    </x-workspace.table-scroll>

    <div class="table-pagination">
        {{ $officials->links() }}
    </div>

    <x-record-dialog id="official-create-dialog" title="Add official" icon="badge-check" :open-on-load="$errors->any() && old('_record_form') === 'officials.create'">
        <x-officials.form :modal="true" />
    </x-record-dialog>

    @foreach ($officials as $official)
        <x-record-dialog :id="'official-edit-dialog-'.$official->getKey()" title="Edit official" :description="'Update the details for '.$official->name.'.'" icon="badge-check" :open-on-load="$errors->any() && old('_record_form') === 'officials.edit.'.$official->getKey()">
            <x-officials.form :official="$official" :modal="true" />
        </x-record-dialog>
    @endforeach
@endsection
