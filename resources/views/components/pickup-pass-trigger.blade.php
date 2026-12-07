@props([
    'as' => 'button',
    'label' => 'Verify pickup pass',
])
@if ($as === 'link')
    <a data-pickup-pass-trigger {{ $attributes->merge([
        'href' => '#pickup-pass-dialog',
        'aria-haspopup' => 'dialog',
        'aria-controls' => 'pickup-pass-dialog',
    ]) }}><i data-lucide="qr-code" aria-hidden="true"></i> {{ $slot->isNotEmpty() ? $slot : $label }}</a>
@else
    <button data-pickup-pass-trigger {{ $attributes->merge([
        'type' => 'button',
        'class' => 'button button-primary',
        'aria-haspopup' => 'dialog',
        'aria-controls' => 'pickup-pass-dialog',
    ]) }}><i data-lucide="qr-code" aria-hidden="true"></i> {{ $slot->isNotEmpty() ? $slot : $label }}</button>
@endif
