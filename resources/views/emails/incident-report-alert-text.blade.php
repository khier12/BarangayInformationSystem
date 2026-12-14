@php
    $urgencyText = strtoupper(match (strtolower(trim($urgencyLevel))) {
        'critical' => 'Critical',
        'high' => 'High',
        'low' => 'Low',
        default => 'Moderate',
    });
@endphp
BARANGAY KAY-ANLOG
Barangay Information System

[{!! $urgencyText !!}] NEW INCIDENT REPORT: {!! $categoryLabel !!}
Reference: {!! $referenceNumber !!}
Urgency: {!! $urgencyText !!}@if (filled($urgencyReason)) — {!! $urgencyReason !!}@endif
@if (filled($teamLabel))
Assigned team: {!! $teamLabel !!}
@endif
When: {!! $occurredAt !!} (Philippine time)
Where: {!! $location !!}
@if (filled($evidenceNote))
Evidence: {!! $evidenceNote !!}
@endif

What happened:
{!! $description !!}

@if (filled($sceneSummary) || filled($suggestedFirstAction))
AI FIELD ASSESSMENT
@if (filled($sceneSummary))
Observed scene: {!! $sceneSummary !!}
@endif
@if (filled($suggestedFirstAction))
Suggested first action: {!! $suggestedFirstAction !!}
@endif
@if (filled($matchNote))
Photo check: {!! $matchNote !!}
@endif

@endif
@if ($identityConfidential)
CONFIDENTIAL REPORT
The resident requested that their identity remain confidential. Share these details only with the duty team handling the report.

@endif
Once your team has responded, coordinate with the Barangay Kay-Anlog admin office using reference {!! $referenceNumber !!} so the report can be marked resolved and closed. Resident identity and attachments are not included in this email.

Your community, connected.
An automated message from Barangay Kay-Anlog.
