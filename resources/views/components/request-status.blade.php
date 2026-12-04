@props(['status'])

<span {{ $attributes->class([
    'resident-badge',
    'resident-badge-awaiting-payment' => in_array($status, ['Awaiting Payment', 'For Pickup', 'Accepted', 'Scheduled', 'Under Mediation'], true),
    'resident-badge-completed' => in_array($status, ['Completed', 'Released', 'Settled'], true),
    'resident-badge-declined' => in_array($status, ['Declined', 'Dismissed'], true),
]) }}>{{ $status }}</span>
