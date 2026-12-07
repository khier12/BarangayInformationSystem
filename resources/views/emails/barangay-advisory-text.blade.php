BARANGAY KAY-ANLOG — OFFICIAL CIVIC ADVISORY
=============================================

[{{ strtoupper($severityLabel) }}] {{ $categoryLabel }}
{{ $title }}

Magandang araw, {{ $residentName }},

{{ $bodyMessage }}

@if ($affectedScope)
Affected Area: {{ $affectedScope }}
@endif
@if ($sourceLabel)
Source: {{ $sourceLabel }}
@endif
Published: {{ $publishedAt }} (PHT)

View live updates in Kay-Anlog Connect:
{{ $portalUrl }}
