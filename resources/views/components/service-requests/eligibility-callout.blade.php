@props(['status' => 'clear'])

@if ($status !== 'clear')
    <div {{ $attributes->merge([
        'class' => 'staff-eligibility-callout staff-eligibility-callout--'.$status,
        'role' => 'status',
    ]) }}>
        <i data-lucide="{{ $status === 'danger' ? 'circle-x' : 'flag' }}" aria-hidden="true"></i>
        <p>
            {{ $slot->isNotEmpty()
                ? $slot
                : ($status === 'danger'
                    ? 'Flagged record detected in automated eligibility checks. Review the derogatory or missing record notice before approving.'
                    : 'One or more items need attention in the automated eligibility checks. Verify before approving.') }}
        </p>
    </div>
@endif
