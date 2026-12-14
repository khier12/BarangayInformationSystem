@extends('layouts.app')

@section('title', 'Incident Report '.$incidentReport->reference_number.' | Barangay Information System')

@section('breadcrumb')
    <a href="{{ route('incident-reports.index') }}">Incident reports</a><i data-lucide="chevron-right" aria-hidden="true"></i><strong>{{ $incidentReport->reference_number }}</strong>
@endsection

@section('content')
    @php
        $hasAiCard = $canAnalyzePhoto || is_array($incidentReport->ai_analysis);
        $ai = is_array($incidentReport->ai_analysis) ? $incidentReport->ai_analysis : null;
        $urgencyLevel = $ai['urgency_level'] ?? 'moderate';
        $urgencyTone = match ($urgencyLevel) {
            'critical', 'high' => 'danger',
            'moderate' => 'warning',
            default => 'neutral',
        };
        $photoMatches = (bool) ($ai['photo_matches_report'] ?? true);
    @endphp
    <div class="staff-requests-page"
        data-live-target="staff-incident-report-detail"
        @if ($incidentReport->status !== \App\Models\IncidentReport::STATUS_CLOSED)
            data-live-refresh="{{ route('staff.live-status', ['scope' => 'incident-report', 'id' => $incidentReport->id]) }}"
            data-live-signature="{{ \App\Support\LiveSignatures::staffIncidentReport($incidentReport) }}"
        @endif>
        <x-workspace.page-header :title="$incidentReport->categoryLabel()" :description="$incidentReport->reference_number.' · Submitted '.$incidentReport->created_at->timezone('Asia/Manila')->format('M j, Y \a\t g:i A')" icon="message-square-warning">
            <x-slot:status><x-incident-status :status="$incidentReport->status" /></x-slot:status>
        </x-workspace.page-header>

        <div class="staff-request-detail-grid incident-staff-grid {{ $hasAiCard ? 'has-ai-sidebar' : '' }}">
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

                @if ($hasAiCard)
                    @include('incident-reports.staff._handle-card')
                @endif
            </div>

            @if ($hasAiCard)
                <aside class="staff-request-detail-card incident-ai-card" aria-labelledby="staff-incident-ai-title">
                    <div class="incident-ai-header">
                        <div class="incident-ai-title-group">
                            <span class="staff-request-card-icon"><i data-lucide="sparkles" aria-hidden="true"></i></span>
                            <div>
                                <h2 id="staff-incident-ai-title">AI Visual Inspection</h2>
                                <p>Automated photo triage powered by NVIDIA Vision AI.</p>
                            </div>
                        </div>
                        @if ($canAnalyzePhoto && $aiVisionConfigured)
                            <form method="POST" action="{{ route('incident-reports.analyze-photo', $incidentReport) }}" class="incident-ai-trigger-form" onsubmit="const btn=this.querySelector('button'); if(btn){btn.disabled=true; btn.textContent='Analyzing photo…';}">
                                @csrf
                                <button type="submit" class="button {{ $ai ? 'button-outline' : 'button-primary' }} incident-ai-trigger-btn">
                                    <i data-lucide="{{ $ai ? 'refresh-cw' : 'sparkles' }}" aria-hidden="true"></i>
                                    <span>{{ $ai ? 'Re-analyze' : 'Analyze photo' }}</span>
                                </button>
                            </form>
                        @endif
                    </div>

                    @if ($ai !== null)
                        <div class="incident-ai-hero {{ $canViewIdentity && $canAnalyzePhoto ? 'has-preview' : '' }}">
                            @if ($canViewIdentity && $canAnalyzePhoto)
                                <a href="{{ route('incident-reports.evidence', ['incidentReport' => $incidentReport, 'inline' => 1]) }}" target="_blank" rel="noopener noreferrer" class="incident-ai-photo-link" title="Open full uploaded photo">
                                    <img src="{{ route('incident-reports.evidence', ['incidentReport' => $incidentReport, 'inline' => 1]) }}" alt="Submitted evidence photo for {{ $incidentReport->reference_number }}">
                                </a>
                            @endif
                            <div class="incident-ai-hero-copy">
                                <div class="incident-ai-badges">
                                    <span class="incident-ai-pill is-{{ $urgencyTone }}">Urgency: {{ ucfirst($urgencyLevel) }}</span>
                                    <span class="incident-ai-pill {{ $photoMatches ? 'is-verified' : 'is-warning' }}">
                                        <i data-lucide="{{ $photoMatches ? 'check' : 'triangle-alert' }}" aria-hidden="true"></i>
                                        <span>{{ $photoMatches ? 'Photo matches report' : 'Needs staff verification' }}</span>
                                    </span>
                                </div>
                                <p class="incident-ai-summary">{{ $ai['scene_summary'] ?? 'Uploaded incident photo inspected.' }}</p>
                            </div>
                        </div>

                        <dl class="incident-ai-grid">
                            <div>
                                <dt>AI Category</dt>
                                <dd>{{ $ai['detected_category_label'] ?? $incidentReport->categoryLabel() }}</dd>
                            </div>
                            <div>
                                <dt>Recommended Team</dt>
                                <dd>{{ $ai['recommended_team_label'] ?? $incidentReport->suggestedTeamLabel() }}</dd>
                            </div>
                            <div>
                                <dt>Urgency Assessment</dt>
                                <dd>{{ $ai['urgency_reason'] ?? 'Assessed from visible scene conditions.' }}</dd>
                            </div>
                            <div>
                                <dt>Verification Note</dt>
                                <dd>{{ $ai['match_note'] ?? 'Visual evidence compared with the submitted description.' }}</dd>
                            </div>
                            <div class="incident-ai-grid-action">
                                <dt>Suggested First Action</dt>
                                <dd>{{ $ai['suggested_first_action'] ?? 'Dispatch the assigned barangay team to verify the location.' }}</dd>
                            </div>
                        </dl>
                    @else
                        <div class="incident-ai-hero {{ $canViewIdentity && $canAnalyzePhoto ? 'has-preview' : '' }}">
                            @if ($canViewIdentity && $canAnalyzePhoto)
                                <a href="{{ route('incident-reports.evidence', ['incidentReport' => $incidentReport, 'inline' => 1]) }}" target="_blank" rel="noopener noreferrer" class="incident-ai-photo-link" title="Open full uploaded photo">
                                    <img src="{{ route('incident-reports.evidence', ['incidentReport' => $incidentReport, 'inline' => 1]) }}" alt="Submitted evidence photo for {{ $incidentReport->reference_number }}">
                                </a>
                            @endif
                            <p class="incident-action-help" style="margin: 0;">
                                @if ($aiVisionConfigured)
                                    Click <strong>Analyze photo</strong> to inspect this photo for hazard urgency, scene summary, report verification, and recommended response team.
                                @else
                                    Set <code>NVIDIA_API_KEY</code> in <code>.env</code> to enable automated AI visual triage for uploaded Online Sumbong photos.
                                @endif
                            </p>
                        </div>
                    @endif
                </aside>
            @else
                @include('incident-reports.staff._handle-card')
            @endif
        </div>
    </div>
@endsection
