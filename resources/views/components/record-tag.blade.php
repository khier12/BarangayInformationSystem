@props(['tone' => 'neutral'])
@php
    $modifier = match ($tone) {
        'accent' => 'record-tag--accent',
        'muted' => 'record-tag--muted',
        default => '',
    };
@endphp
<span {{ $attributes->merge(['class' => trim('record-tag '.$modifier)]) }}>{{ $slot }}</span>
