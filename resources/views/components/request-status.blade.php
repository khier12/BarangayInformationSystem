@props(['status'])

<span {{ $attributes->class([
    'resident-badge',
    'resident-badge-awaiting-payment' => in_array($status, ['Awaiting Payment', 'For Pickup'], true),
    'resident-badge-completed' => in_array($status, ['Completed', 'Released'], true),
    'resident-badge-declined' => $status === 'Declined',
]) }}>{{ $status }}</span>
