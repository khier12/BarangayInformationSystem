@extends('layouts.app')

@section('title')
    Households | Barangay Information System
@endsection

@section('breadcrumb')
    <span>Workspace</span>
    <i data-lucide="chevron-right"></i>
    <strong>Households</strong>
@endsection

@section('content')
    <x-workspace.page-header title="Household Registry" description="Manage household records, addresses, and registered family members." icon="house">
        <x-slot:actions>
            <a href="{{ route('households.create') }}" class="button button-primary" data-household-dialog-trigger data-household-create-trigger aria-haspopup="dialog" aria-controls="household-create-dialog"><i data-lucide="plus" aria-hidden="true"></i> Add household</a>
        </x-slot:actions>
    </x-workspace.page-header>

    <!-- Search & Filters -->
    <div class="search-filter-card">
        <form method="GET" action="{{ route('households.index') }}" class="search-filter-form">
            <div class="search-input-group">
                <i data-lucide="search" class="search-icon" aria-hidden="true"></i>
                <input type="search" name="search" value="{{ request('search') }}" placeholder="Search household number, head, or address..." aria-label="Search households">
            </div>
            <button type="submit" class="search-button-primary">
                <i data-lucide="search" aria-hidden="true"></i>
                <span>Search</span>
            </button>
            @if(request('search'))
                <a href="{{ route('households.index') }}" class="search-button-reset">
                    <i data-lucide="rotate-ccw" aria-hidden="true"></i>
                    <span>Reset</span>
                </a>
            @endif
        </form>
    </div>

    <!-- Data Table -->
    <x-workspace.table-scroll label="Household records">
        <table class="workspace-table">
            <thead>
                <tr>
                    <th>Household #</th>
                    <th>Household Head</th>
                    <th>Address</th>
                    <th class="table-cell-center">Family Members</th>
                    <th class="table-cell-right">Actions</th>
                </tr>
            </thead>
            <tbody>
                @forelse ($households as $household)
                    <tr>
                        <td>
                            <a href="{{ route('households.show', [$household]) }}" class="table-primary-link">
                                {{ $household->household_number }}
                            </a>
                        </td>
                        <td><strong>{{ $household->household_head }}</strong></td>
                        <td class="table-muted">{{ $household->address }}</td>
                        <td class="table-cell-center">
                            <x-record-tag>{{ $household->residents_count }} members</x-record-tag>
                        </td>
                        <td class="table-cell-right">
                            <div class="table-row-actions">
                                <a href="{{ route('households.edit', [$household]) }}" class="table-btn" data-household-dialog-trigger aria-haspopup="dialog" aria-controls="household-edit-dialog-{{ $household->getKey() }}">
                                    Edit
                                </a>
                                <form method="POST" action="{{ route('households.destroy', [$household]) }}" onsubmit="return confirm('Are you sure you want to delete this household?');" data-confirm-title="Delete household?" data-confirm-message="Delete household {{ $household->household_number }}?" data-confirm-label="Delete household">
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
                            No households found.
                        </td>
                    </tr>
                @endforelse
            </tbody>
        </table>
    </x-workspace.table-scroll>

    <div class="table-pagination">
        {{ $households->links() }}
    </div>

    <x-record-dialog id="household-create-dialog" title="Add household" description="The household number is assigned automatically." icon="house" :compact="true" data-household-dialog data-household-create-dialog :open-on-load="! old('_household_edit_id') && ($errors->has('household_head') || $errors->has('address'))">
        <x-households.create-form :modal="true" />
    </x-record-dialog>

    @foreach ($households as $household)
        <x-record-dialog :id="'household-edit-dialog-'.$household->getKey()" title="Edit household" icon="house" :compact="true" data-household-dialog :open-on-load="$errors->any() && old('_household_edit_id') === (string) $household->getKey()">
            <x-households.edit-form :household="$household" :modal="true" />
        </x-record-dialog>
    @endforeach
@endsection
