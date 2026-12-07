@extends('layouts.app')

@section('title')
    Household {{ $household->household_number }} | Barangay Information System
@endsection

@section('breadcrumb')
    <a href="{{ route('households.index') }}" style="color: inherit; text-decoration: none;">Households</a>
    <i data-lucide="chevron-right"></i>
    <strong>{{ $household->household_number }}</strong>
@endsection

@section('content')
    <x-workspace.page-header :title="'Household: '.$household->household_number" description="Household details and registered family members." icon="house">
        <x-slot:actions>
            <a href="{{ route('households.edit', [$household]) }}" class="button button-primary" data-household-dialog-trigger aria-haspopup="dialog" aria-controls="household-edit-dialog-{{ $household->getKey() }}"><i data-lucide="pencil" aria-hidden="true"></i> Edit household</a>
        </x-slot:actions>
    </x-workspace.page-header>

    <!-- Info Cards -->
    <div class="record-info-grid">
        <div class="record-info-card">
            <span class="record-info-label">Household Head</span>
            <h2 class="record-info-value">{{ $household->household_head }}</h2>
        </div>

        <div class="record-info-card">
            <span class="record-info-label">Address</span>
            <h2 class="record-info-value">{{ $household->address }}</h2>
        </div>

        <div class="record-info-card">
            <span class="record-info-label">Total Members</span>
            <h2 class="record-info-value record-info-value--accent">{{ $household->residents->count() }}</h2>
        </div>
    </div>

    <!-- Family Members / Residents Table -->
    <x-workspace.table-scroll label="Household residents">
        <x-slot:heading>
            <div class="table-section-heading">
                <h3>Residents</h3>
            </div>
        </x-slot:heading>

        <table class="workspace-table">
            <thead>
                <tr>
                    <th>Name</th>
                    <th>Gender</th>
                    <th>Civil Status</th>
                    <th>Birthdate</th>
                    <th>Contact Number</th>
                    <th>Voter Status</th>
                </tr>
            </thead>
            <tbody>
                @forelse ($household->residents as $resident)
                    <tr>
                        <td><strong>{{ $resident->full_name }}</strong></td>
                        <td>{{ $resident->gender }}</td>
                        <td>{{ $resident->civil_status }}</td>
                        <td class="table-muted">
                            {{ $resident->birthdate ? $resident->birthdate->format('M d, Y') : '-' }}
                        </td>
                        <td class="table-muted">{{ $resident->contact_number ?? 'N/A' }}</td>
                        <td>
                            @if ($resident->is_voter)
                                <x-record-tag tone="accent">Registered Voter</x-record-tag>
                            @else
                                <x-record-tag tone="muted">Non-Voter</x-record-tag>
                            @endif
                        </td>
                    </tr>
                @empty
                    <tr>
                        <td colspan="6" class="table-empty-cell">
                            No residents registered in this household.
                        </td>
                    </tr>
                @endforelse
            </tbody>
        </table>
    </x-workspace.table-scroll>

    <x-record-dialog :id="'household-edit-dialog-'.$household->getKey()" title="Edit household" :compact="true" icon="house" :open-on-load="$errors->any() && old('_household_edit_id') === (string) $household->getKey()">
        <x-households.edit-form :household="$household" :modal="true" :return-to-details="true" />
    </x-record-dialog>
@endsection
