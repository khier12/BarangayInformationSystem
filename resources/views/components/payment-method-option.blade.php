@props([
    'action',
    'title',
    'description',
    'icon',
    'provider' => null,
    'disabled' => false,
])

<form method="POST" action="{{ $action }}" {{ $attributes->merge(['class' => 'payment-method-choice']) }}>
    @csrf
    @if ($provider !== null)
        <input type="hidden" name="provider" value="{{ $provider }}">
    @endif
    <button type="submit" @disabled($disabled)>
        <span><i data-lucide="{{ $icon }}" aria-hidden="true"></i></span>
        <strong>{{ $title }}</strong>
        <small>{{ $description }}</small>
    </button>
</form>
