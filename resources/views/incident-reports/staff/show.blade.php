@extends('layouts.app')

@section('title', 'Incident Report '.$incidentReport->reference_number.' | Barangay Information System')

@section('breadcrumb')
    <a href="{{ route('incident-reports.index') }}">Incident reports</a><i data-lucide="chevron-right" aria-hidden="true"></i><strong>{{ $incidentReport->reference_number }}</strong>
@endsection

@section('content')
    <div class="staff-requests-page"
        data-live-target="staff-incident-report-detail"
        @if ($incidentReport->status !== \App\Models\IncidentReport::STATUS_CLOSED)
            data-live-refresh="{{ route('staff.live-status', ['scope' => 'incident-report', 'id' => $incidentReport->id]) }}"
            data-live-signature="{{ \App\Support\LiveSignatures::staffIncidentReport($incidentReport) }}"
        @endif>
        <x-workspace.page-header :title="$incidentReport->categoryLabel()" :description="$incidentReport->reference_number.' · Submitted '.$incidentReport->created_at->timezone('Asia/Manila')->format('M j, Y \a\t g:i A')" icon="message-square-warning">
            <x-slot:status><x-incident-status :status="$incidentReport->status" /></x-slot:status>
        </x-workspace.page-header>
        <div class="staff-request-detail-grid incident-staff-grid">
            <div class="incident-detail-main">
                <section class="staff-request-detail-card" aria-labelledby="staff-incident-details-title">
                    <div class="staff-request-card-heading"><span class="staff-request-card-icon"><i data-lucide="clipboard-list" aria-hidden="true"></i></span><div><h2 id="staff-incident-details-title">Incident details</h2><p>Review the report before taking responsibility.</p></div></div>
                    <dl class="staff-request-fields">
                        <div><dt>Category</dt><dd>{{ $incidentReport->categoryLabel() }}</dd></div>
                        <div><dt>Occurred</dt><dd>{{ $incidentReport->occurred_at->timezone('Asia/Manila')->format('M j, Y \a\t g:i A') }}</dd></div>
                        <div><dt>Location</dt><dd>{{ $incidentReport->location }}</dd></div>
                        <div><dt>Suggested team</dt><dd>{{ $incidentReport->suggestedTeamLabel() }}</dd></div>
                        <div><dt>Resident</dt><dd>{{ $canViewIdentity ? ($incidentReport->resident?->full_name ?? 'Resident record unavailable') : ($incidentReport->status === 'Submitted' ? 'Confidential until you accept this report' : 'Confidential to the assigned staff member') }}</dd></div>
                        <div><dt>Assigned team</dt><dd>{{ $incidentReport->assignedTeamLabel() ?? 'Awaiting assignment' }}</dd></div>
                        <div class="staff-request-field-long"><dt>What happened</dt><dd>{{ $incidentReport->description }}</dd></div>
                        @if ($incidentReport->evidence_path && $canViewIdentity)
                            <div class="staff-request-field-long"><dt>Attachment</dt><dd><a href="{{ route('incident-reports.evidence', $incidentReport) }}"><i data-lucide="download" aria-hidden="true"></i> Download {{ $incidentReport->evidence_original_name }}</a></dd></div>
                        @endif
                    </dl>
                    @if ($incidentReport->keep_identity_confidential)
                        <p class="incident-privacy-note"><i data-lucide="lock-keyhole" aria-hidden="true"></i> Confidential report. The resident's identity is hidden from staff who are not handling it. Avoid including identifying details in messages or alerts.</p>
                    @endif
                </section>
                <section class="staff-request-detail-card incident-action-card" aria-labelledby="staff-incident-action-title">
                <div class="staff-request-card-heading"><span class="staff-request-card-icon"><i data-lucide="badge-check" aria-hidden="true"></i></span><div><h2 id="staff-incident-action-title">Handle this report</h2><p>Every status change is shared with the resident.</p></div></div>
                @if ($incidentReport->status === 'Submitted')
                    @can('update', $incidentReport)
                    <form method="POST" action="{{ route('incident-reports.update', $incidentReport) }}" class="incident-action-form">
                        @csrf
                        <p class="incident-action-help">Suggested team: <strong>{{ $incidentReport->suggestedTeamLabel() }}</strong>. Dispatch immediately or close in one step if already handled.</p>
                        <details class="complaint-optional-fields" @if ($errors->has('team') || $errors->has('message')) open @endif>
                            <summary>Change team or add a message <span>(optional)</span></summary>
                            <div class="complaint-optional-body">
                                <div class="resident-field"><x-form.label for="team" required>Assign team</x-form.label><x-form.select name="team" required :aria-invalid="$errors->has('team') ? 'true' : 'false'" :aria-describedby="$errors->has('team') ? 'team-error' : null">@foreach (\App\Models\IncidentReport::TEAM_LABELS as $value => $label)<option value="{{ $value }}" @selected(old('team', $incidentReport->suggested_team) === $value)>{{ $label }}</option>@endforeach</x-form.select><x-form.error :message="$errors->first('team')" :id="'team-error'" /></div>
                                <div class="resident-field"><x-form.label for="message">Message to resident</x-form.label><x-form.textarea name="message" rows="3" maxlength="2000" placeholder="Add a personal update if needed." :aria-invalid="$errors->has('message') ? 'true' : 'false'" :aria-describedby="$errors->has('message') ? 'message-error' : null">{{ old('message') }}</x-form.textarea><x-form.error :message="$errors->first('message')" :id="'message-error'" /></div>
                            </div>
                        </details>
                        <div class="staff-request-review-actions">
                            <button type="submit" name="action" value="respond" class="button button-primary"><i data-lucide="arrow-right" aria-hidden="true"></i> Accept &amp; respond</button>
                            <button type="submit" name="action" value="close" class="button button-outline"><i data-lucide="check" aria-hidden="true"></i> Resolve &amp; close</button>
                            <button type="submit" name="action" value="accept" class="button button-outline">Assign only</button>
                        </div>
                    </form>
                    @endcan
                @elseif (auth()->user()?->can('update', $incidentReport) && $incidentReport->assigned_to === auth()->id() && $incidentReport->nextStatus())
                    <form method="POST" action="{{ route('incident-reports.update', $incidentReport) }}" class="incident-action-form">
                        @csrf
                        <p class="incident-action-help">
                            @if ($incidentReport->status === \App\Models\IncidentReport::STATUS_RESPONDING)
                                Ready to finish? Resolve and close this report in one click, or mark it resolved first.
                            @elseif ($incidentReport->status === \App\Models\IncidentReport::STATUS_ASSIGNED)
                                Start responding or close this report immediately if already resolved.
                            @else
                                Next status: <strong>{{ $incidentReport->nextStatus() }}</strong>. Add a closing note if needed.
                            @endif
                        </p>
                        <details class="complaint-optional-fields" @if ($errors->has('message')) open @endif>
                            <summary>Add a message to the resident <span>(optional)</span></summary>
                            <div class="complaint-optional-body"><div class="resident-field"><x-form.label for="message">Message to resident</x-form.label><x-form.textarea name="message" rows="3" maxlength="2000" placeholder="Share a helpful update or resolution note." :aria-invalid="$errors->has('message') ? 'true' : 'false'" :aria-describedby="$errors->has('message') ? 'message-error' : null">{{ old('message') }}</x-form.textarea><x-form.error :message="$errors->first('message')" :id="'message-error'" /></div></div>
                        </details>
                        <div class="staff-request-review-actions">
                            @if ($incidentReport->status === \App\Models\IncidentReport::STATUS_RESPONDING)
                                <button type="submit" name="action" value="close" class="button button-primary"><i data-lucide="check" aria-hidden="true"></i> Resolve &amp; close</button>
                                <button type="submit" name="action" value="advance" class="button button-outline">Mark Resolved only</button>
                            @elseif ($incidentReport->status === \App\Models\IncidentReport::STATUS_ASSIGNED)
                                <button type="submit" name="action" value="advance" class="button button-primary">Mark Responding <i data-lucide="arrow-right" aria-hidden="true"></i></button>
                                <button type="submit" name="action" value="close" class="button button-outline"><i data-lucide="check" aria-hidden="true"></i> Resolve &amp; close</button>
                            @else
                                <button type="submit" name="action" value="advance" class="button button-primary"><i data-lucide="check" aria-hidden="true"></i> Mark Closed</button>
                            @endif
                        </div>
                    </form>
                @else
                    <p class="incident-action-help">{{ $incidentReport->status === 'Closed' ? 'This report is closed.' : 'Assigned to '.$incidentReport->assignee?->name.'. Only the assigned staff member can update its status.' }}</p>
                @endif
                </section>
            </div>
            <aside class="staff-request-detail-card incident-staff-timeline" aria-labelledby="staff-incident-timeline-title">
                <div class="staff-request-card-heading"><span class="staff-request-card-icon"><i data-lucide="history" aria-hidden="true"></i></span><div><h2 id="staff-incident-timeline-title">Status history</h2><p>These messages are visible to the resident.</p></div></div>
                <ol class="incident-timeline">
                    @foreach ($incidentReport->updates as $update)
                        <li><span class="incident-timeline-dot" aria-hidden="true"></span><div><x-incident-status :status="$update->status" /><time datetime="{{ $update->created_at->toIso8601String() }}">{{ $update->created_at->timezone('Asia/Manila')->format('M j, Y \a\t g:i A') }}</time><p>{{ $update->message }}</p></div></li>
                    @endforeach
                </ol>
            </aside>
        </div>
    </div>
@endsection
