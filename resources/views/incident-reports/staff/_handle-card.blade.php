<section class="staff-request-detail-card incident-action-card" aria-labelledby="staff-incident-action-title">
    <div class="staff-request-card-heading"><span class="staff-request-card-icon"><i data-lucide="badge-check" aria-hidden="true"></i></span><div><h2 id="staff-incident-action-title">Handle this report</h2><p>Automatically routed to the appropriate barangay team.</p></div></div>
    @if ($incidentReport->status !== \App\Models\IncidentReport::STATUS_CLOSED && auth()->user()?->can('update', $incidentReport) && ($incidentReport->assigned_to === null || $incidentReport->assigned_to === auth()->id()))
        <form method="POST" action="{{ route('incident-reports.update', $incidentReport) }}" class="incident-action-form">
            @csrf
            <p class="incident-action-help">Routed to <strong>{{ $incidentReport->assignedTeamLabel() ?? $incidentReport->suggestedTeamLabel() }}</strong>. Once the issue has been handled, resolve and close this report in one click.</p>
            <details class="complaint-optional-fields" @if ($errors->has('team') || $errors->has('message')) open @endif>
                <summary>Add a closing note or change team <span>(optional)</span></summary>
                <div class="complaint-optional-body">
                    <div class="resident-field"><x-form.label for="team" required>Response team</x-form.label><x-form.select name="team" required :aria-invalid="$errors->has('team') ? 'true' : 'false'" :aria-describedby="$errors->has('team') ? 'team-error' : null">@foreach (\App\Models\IncidentReport::TEAM_LABELS as $value => $label)<option value="{{ $value }}" @selected(old('team', $incidentReport->assigned_team ?? $incidentReport->suggested_team) === $value)>{{ $label }}</option>@endforeach</x-form.select><x-form.error :message="$errors->first('team')" :id="'team-error'" /></div>
                    <div class="resident-field"><x-form.label for="message">Closing note to resident</x-form.label><x-form.textarea name="message" rows="3" maxlength="2000" placeholder="Share what action was taken before closing." :aria-invalid="$errors->has('message') ? 'true' : 'false'" :aria-describedby="$errors->has('message') ? 'message-error' : null">{{ old('message') }}</x-form.textarea><x-form.error :message="$errors->first('message')" :id="'message-error'" /></div>
                </div>
            </details>
            <div class="staff-request-review-actions">
                <button type="submit" name="action" value="close" class="button button-primary"><i data-lucide="check" aria-hidden="true"></i> Resolve &amp; close</button>
            </div>
        </form>
    @else
        <p class="incident-action-help">{{ $incidentReport->status === \App\Models\IncidentReport::STATUS_CLOSED ? 'This report has been resolved and closed.' : 'Assigned to '.$incidentReport->assignee?->name.'. Only the assigned staff member can close this report.' }}</p>
    @endif
</section>
