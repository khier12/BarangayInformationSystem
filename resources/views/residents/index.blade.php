@extends('layouts.app')

@section('title')
    Residents | Barangay Information System
@endsection

@section('breadcrumb')
    <span>Workspace</span>
    <i data-lucide="chevron-right"></i>
    <strong>Residents</strong>
@endsection

@section('content')
    <x-workspace.page-header title="Resident Registry" description="Manage community residents, demographics, and voter registration records." icon="users-round">
        <x-slot:actions>
            @can('create', \App\Models\Resident::class)
                <a href="{{ route('residents.create') }}" class="button button-primary" data-record-dialog-trigger aria-haspopup="dialog" aria-controls="resident-create-dialog"><i data-lucide="user-plus" aria-hidden="true"></i> Register resident</a>
            @endcan
        </x-slot:actions>
    </x-workspace.page-header>

    <!-- Search & Filters -->
    <div class="search-filter-card">
        <form method="GET" action="{{ route('residents.index') }}" class="search-filter-form">
            <div class="search-input-group">
                <i data-lucide="search" class="search-icon" aria-hidden="true"></i>
                <input type="search" name="search" value="{{ request('search') }}" placeholder="Search by name, address, or contact..." aria-label="Search residents">
            </div>
            
            <select name="gender" class="search-select" aria-label="Filter by gender">
                <option value="">All Genders</option>
                <option value="Male" {{ request('gender') == 'Male' ? 'selected' : '' }}>Male</option>
                <option value="Female" {{ request('gender') == 'Female' ? 'selected' : '' }}>Female</option>
            </select>

            <select name="is_voter" class="search-select" aria-label="Filter by voter status">
                <option value="">All Voters</option>
                <option value="1" {{ request('is_voter') === '1' ? 'selected' : '' }}>Registered Voters</option>
                <option value="0" {{ request('is_voter') === '0' ? 'selected' : '' }}>Non-Voters</option>
            </select>

            @if ($sectors->isNotEmpty())
                <select name="sector" class="search-select" aria-label="Filter by sector">
                    <option value="">All Sectors</option>
                    @foreach ($sectors as $sectorOption)
                        <option value="{{ $sectorOption->slug }}" {{ request('sector') === $sectorOption->slug ? 'selected' : '' }}>{{ $sectorOption->name }}</option>
                    @endforeach
                </select>
            @endif

            <button type="submit" class="search-button-primary">
                <i data-lucide="search" aria-hidden="true"></i>
                <span>Filter</span>
            </button>
            @if(request('search') || request('gender') || request('is_voter') !== null || request('sector'))
                <a href="{{ route('residents.index') }}" class="search-button-reset">
                    <i data-lucide="rotate-ccw" aria-hidden="true"></i>
                    <span>Reset</span>
                </a>
            @endif
        </form>
    </div>

    <!-- Data Table -->
    <x-workspace.table-scroll label="Resident records">
        <table class="workspace-table">
            <thead>
                <tr>
                    <th>Full Name</th>
                    <th>Household</th>
                    <th>Gender &amp; Age</th>
                    <th>Civil Status</th>
                    <th>Address</th>
                    <th>Voter</th>
                    <th class="table-cell-right">Actions</th>
                </tr>
            </thead>
            <tbody>
                @forelse ($residents as $resident)
                    <tr>
                        <td>
                            <a href="{{ route('residents.show', [$resident]) }}" class="table-primary-link">
                                {{ $resident->full_name }}
                            </a>
                            @if($resident->contact_number)
                                <div class="table-subtext">
                                    <i data-lucide="phone" aria-hidden="true"></i> {{ $resident->contact_number }}
                                </div>
                            @endif
                            @if ($resident->sectors->isNotEmpty())
                                <div style="display: flex; flex-wrap: wrap; gap: 4px; margin-top: 4px;">
                                    @foreach ($resident->sectors as $sector)
                                        <x-record-tag tone="muted">{{ $sector->name }}</x-record-tag>
                                    @endforeach
                                </div>
                            @endif
                        </td>
                        <td>
                            @if($resident->household)
                                <a href="{{ route('households.show', [$resident->household]) }}" class="table-action-link">
                                    {{ $resident->household->household_number }}
                                </a>
                                <div class="table-subtext">Head: {{ $resident->household->household_head }}</div>
                            @else
                                <span class="table-muted-soft">No Household</span>
                            @endif
                        </td>
                        <td>
                            <span>{{ $resident->gender }}</span>,
                            <span class="table-muted">
                                {{ $resident->birthdate ? $resident->birthdate->age . ' yrs old' : 'N/A' }}
                            </span>
                        </td>
                        <td class="table-muted">
                            {{ $resident->civil_status }}
                        </td>
                        <td class="table-muted table-cell-truncate" title="{{ $resident->address }}">
                            {{ $resident->address }}
                        </td>
                        <td>
                            @if ($resident->is_voter)
                                <x-record-tag tone="accent">Voter</x-record-tag>
                            @else
                                <x-record-tag tone="muted">Non-Voter</x-record-tag>
                            @endif
                        </td>
                        <td class="table-cell-right">
                            <div class="table-row-actions">
                                @can('update', $resident)
                                    <a href="{{ route('residents.edit', [$resident]) }}" class="table-btn" data-record-dialog-trigger aria-haspopup="dialog" aria-controls="resident-edit-dialog-{{ $resident->getKey() }}">
                                        Edit
                                    </a>
                                @endcan
                                @can('delete', $resident)
                                    <form method="POST" action="{{ route('residents.destroy', [$resident]) }}" onsubmit="return confirm('Are you sure you want to delete this resident record?');" data-confirm-title="Delete resident?" data-confirm-message="Delete the resident record for {{ $resident->full_name }}?" data-confirm-label="Delete resident">
                                        @csrf
                                        @method('DELETE')
                                        <button type="submit" class="record-delete">
                                            Delete
                                        </button>
                                    </form>
                                @endcan
                            </div>
                        </td>
                    </tr>
                @empty
                    <tr>
                        <td colspan="7" class="table-empty-cell">
                            No resident records found.
                        </td>
                    </tr>
                @endforelse
            </tbody>
        </table>
    </x-workspace.table-scroll>

    <div class="table-pagination">
        {{ $residents->links() }}
    </div>

    <x-record-dialog id="resident-create-dialog" title="Register resident" icon="users-round" :wide="true" :open-on-load="$errors->any() && old('_record_form') === 'residents.create'">
        <x-residents.form :households="$households" :sectors="$sectors" :modal="true" />
    </x-record-dialog>

    @foreach ($residents as $resident)
        <x-record-dialog :id="'resident-edit-dialog-'.$resident->getKey()" title="Edit resident" :description="'Update the details for '.$resident->full_name.'.'" icon="users-round" :wide="true" :open-on-load="$errors->any() && old('_record_form') === 'residents.edit.'.$resident->getKey()">
            <x-residents.form :resident="$resident" :households="$households" :sectors="$sectors" :modal="true" />
        </x-record-dialog>
    @endforeach
@endsection
