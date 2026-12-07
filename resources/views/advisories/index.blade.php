@extends('layouts.app')

@section('title', 'Safety & Advisories | Barangay Information System')

@section('content')
    <x-workspace.page-header
        title="Civic Safety & Advisories"
        description="Live weather, PAGASA heat index, Taal Vog air quality, USGS earthquakes, and official Walang Pasok broadcasts for Barangay Kay-Anlog."
        icon="megaphone"
    >
        <x-slot:actions>
            <form method="POST" action="{{ route('advisories.refresh') }}">
                @csrf
                <button type="submit" class="button button-primary">
                    <i data-lucide="refresh-cw" aria-hidden="true"></i> Refresh live APIs
                </button>
            </form>
        </x-slot:actions>
    </x-workspace.page-header>

    <x-civic-safety-banner :safety="$civicSafety" :advisories="collect()" />

    @if (! empty($civicSafety['suggested_alerts']))
        <section class="advisory-panel" style="margin-top: 1.15rem;" aria-labelledby="suggested-alerts-title">
            <div class="advisory-panel-head">
                <div>
                    <h2 id="suggested-alerts-title">Auto-Detected Alert Triggers</h2>
                    <p>Generated automatically from live environmental sensors and Calamba / Laguna suspension news.</p>
                </div>
                <span class="advisory-pill advisory-pill--warning">{{ count($civicSafety['suggested_alerts']) }} detected</span>
            </div>
            <div class="advisory-suggestion-list">
                @foreach ($civicSafety['suggested_alerts'] as $suggestion)
                    <div class="advisory-suggestion-item {{ ($suggestion['severity'] ?? '') === 'danger' ? 'advisory-suggestion-item--danger' : '' }}">
                        <div class="advisory-suggestion-copy">
                            <strong>{{ $suggestion['title'] }}</strong>
                            <small>{{ $suggestion['trigger_reason'] }}</small>
                        </div>
                        <button
                            type="button"
                            class="button button-primary"
                            data-advisory-draft="{{ json_encode($suggestion) }}"
                        >
                            <i data-lucide="megaphone" aria-hidden="true"></i> Load into publisher
                        </button>
                    </div>
                @endforeach
            </div>
        </section>
    @endif

    <div class="advisory-workspace-grid">
        <section class="advisory-panel" aria-labelledby="publish-advisory-title">
            <div class="advisory-panel-head">
                <div>
                    <h2 id="publish-advisory-title">Publish Official Barangay Advisory</h2>
                    <p>Instantly appears on the Public Portal, Resident Dashboard, and Kay-Anlog Connect mobile app.</p>
                </div>
            </div>

            <div class="advisory-preset-row" aria-label="One-click advisory presets">
                @foreach ($presets as $preset)
                    <button type="button" class="advisory-preset-btn" data-advisory-draft="{{ json_encode($preset) }}">
                        <i data-lucide="zap" aria-hidden="true"></i> {{ $preset['label'] }}
                    </button>
                @endforeach
            </div>

            <form method="POST" action="{{ route('advisories.store') }}" class="advisory-form-grid" id="advisory-publish-form">
                @csrf
                <input type="hidden" name="is_auto_suggested" id="advisory_is_auto_suggested" value="{{ old('is_auto_suggested', '0') }}">

                <div>
                    <x-form.label for="advisory_title" required>Advisory headline</x-form.label>
                    <x-form.input name="title" id="advisory_title" :value="old('title')" required maxlength="160" placeholder="e.g. WALANG PASOK: Class Suspension Due to Extreme Heat Index" />
                    <x-form.error :message="$errors->first('title')" />
                </div>

                <div class="advisory-form-row-2">
                    <div>
                        <x-form.label for="advisory_category" required>Category</x-form.label>
                        <x-form.select name="category" id="advisory_category" required>
                            @foreach (\App\Models\BarangayAdvisory::CATEGORY_LABELS as $key => $label)
                                <option value="{{ $key }}" @selected(old('category', 'class_suspension') === $key)>{{ $label }}</option>
                            @endforeach
                        </x-form.select>
                        <x-form.error :message="$errors->first('category')" />
                    </div>
                    <div>
                        <x-form.label for="advisory_severity" required>Alert level</x-form.label>
                        <x-form.select name="severity" id="advisory_severity" required>
                            <option value="danger" @selected(old('severity', 'danger') === 'danger')>Urgent Alert (Red)</option>
                            <option value="warning" @selected(old('severity') === 'warning')>Advisory (Amber)</option>
                            <option value="info" @selected(old('severity') === 'info')>Information (Blue)</option>
                        </x-form.select>
                        <x-form.error :message="$errors->first('severity')" />
                    </div>
                </div>

                <div>
                    <x-form.label for="advisory_message" required>Advisory details &amp; resident guidance</x-form.label>
                    <x-form.textarea name="message" id="advisory_message" rows="4" required maxlength="1500" placeholder="Explain affected schools/puroks, safety steps, and barangay office instructions...">{{ old('message') }}</x-form.textarea>
                    <x-form.error :message="$errors->first('message')" />
                </div>

                <div class="advisory-form-row-2">
                    <div>
                        <x-form.label for="advisory_affected_scope">Affected levels / puroks</x-form.label>
                        <x-form.input name="affected_scope" id="advisory_affected_scope" :value="old('affected_scope')" maxlength="160" placeholder="e.g. All Levels · Brgy. Kay-Anlog" />
                        <x-form.error :message="$errors->first('affected_scope')" />
                    </div>
                    <div>
                        <x-form.label for="advisory_duration_hours">Active duration</x-form.label>
                        <x-form.select name="duration_hours" id="advisory_duration_hours">
                            <option value="6" @selected((int) old('duration_hours', 18) === 6)>6 hours</option>
                            <option value="12" @selected((int) old('duration_hours', 18) === 12)>12 hours</option>
                            <option value="18" @selected((int) old('duration_hours', 18) === 18)>18 hours (Same-day)</option>
                            <option value="24" @selected((int) old('duration_hours', 18) === 24)>24 hours</option>
                            <option value="48" @selected((int) old('duration_hours', 18) === 48)>48 hours</option>
                        </x-form.select>
                    </div>
                </div>

                <div class="advisory-form-row-2">
                    <div>
                        <x-form.label for="advisory_source_label">Source / Authority</x-form.label>
                        <x-form.input name="source_label" id="advisory_source_label" :value="old('source_label', 'Barangay Kay-Anlog Hall')" maxlength="120" />
                    </div>
                    <div>
                        <x-form.label for="advisory_source_url">Official reference URL (optional)</x-form.label>
                        <x-form.input type="url" name="source_url" id="advisory_source_url" :value="old('source_url')" maxlength="500" placeholder="https://..." />
                        <x-form.error :message="$errors->first('source_url')" />
                    </div>
                </div>

                <label class="advisory-checkbox-card" for="advisory_send_email_blast">
                    <input type="checkbox" name="send_email_blast" id="advisory_send_email_blast" value="1" @checked(old('send_email_blast'))>
                    <span>
                        <strong>Also send email alert to verified residents ({{ number_format($verifiedResidentEmailCount) }})</strong>
                        <small>Dispatches via Brevo in the background right after publishing so parents &amp; students receive immediate email notice.</small>
                    </span>
                </label>

                <div>
                    <button type="submit" class="button button-primary">
                        <i data-lucide="megaphone" aria-hidden="true"></i> Publish advisory now
                    </button>
                </div>
            </form>
        </section>

        <section class="advisory-panel" aria-labelledby="published-advisories-title">
            <div class="advisory-panel-head">
                <div>
                    <h2 id="published-advisories-title">Published Advisories</h2>
                    <p>{{ number_format($activeCount) }} active {{ $activeCount === 1 ? 'advisory' : 'advisories' }} currently displayed to residents.</p>
                </div>
            </div>

            <x-workspace.table-scroll label="Published barangay advisories" :surface="false">
                <table>
                    <thead>
                        <tr>
                            <th>Advisory</th>
                            <th>Status</th>
                            <th>Published</th>
                            <th class="table-cell-right">Actions</th>
                        </tr>
                    </thead>
                    <tbody>
                        @forelse ($advisories as $advisory)
                            @php
                                $currentlyActive = $advisory->is_active && ($advisory->expires_at === null || $advisory->expires_at->isFuture());
                            @endphp
                            <tr>
                                <td>
                                    <div class="advisory-alert-badges" style="margin-bottom: .3rem;">
                                        <span class="advisory-pill advisory-pill--{{ $advisory->severity }}">{{ $advisory->severityLabel() }}</span>
                                        <x-record-tag>{{ $advisory->categoryLabel() }}</x-record-tag>
                                    </div>
                                    <strong style="display:block;color:var(--ink);">{{ $advisory->title }}</strong>
                                    <span class="table-subtext">{{ \Illuminate\Support\Str::limit($advisory->message, 110) }}</span>
                                    @if ($advisory->emails_sent_count > 0)
                                        <span class="table-subtext">Emailed {{ number_format($advisory->emails_sent_count) }} verified {{ $advisory->emails_sent_count === 1 ? 'resident' : 'residents' }}</span>
                                    @endif
                                </td>
                                <td>
                                    <span class="advisory-pill advisory-pill--{{ $currentlyActive ? 'ok' : 'neutral' }}">
                                        {{ $currentlyActive ? 'Live' : ($advisory->is_active ? 'Expired' : 'Archived') }}
                                    </span>
                                </td>
                                <td class="table-muted">
                                    {{ ($advisory->published_at ?? $advisory->created_at)?->timezone('Asia/Manila')->format('M j, Y g:i A') }}
                                    @if ($advisory->expires_at)
                                        <span class="table-subtext">Until {{ $advisory->expires_at->timezone('Asia/Manila')->format('M j, g:i A') }}</span>
                                    @endif
                                </td>
                                <td class="table-cell-right">
                                    <div class="table-row-actions">
                                        <form method="POST" action="{{ route('advisories.toggle', $advisory) }}">
                                            @csrf
                                            @method('PATCH')
                                            <button type="submit" class="button button-outline table-btn">
                                                {{ $currentlyActive ? 'Archive' : 'Reactivate' }}
                                            </button>
                                        </form>
                                        <form method="POST" action="{{ route('advisories.destroy', $advisory) }}" data-confirm="Remove this advisory permanently?">
                                            @csrf
                                            @method('DELETE')
                                            <button type="submit" class="button button-danger-outline table-btn">Delete</button>
                                        </form>
                                    </div>
                                </td>
                            </tr>
                        @empty
                            <tr>
                                <td colspan="4" class="table-empty-cell">
                                    No barangay advisories published yet. Pick a one-click preset on the left or compose a custom announcement.
                                </td>
                            </tr>
                        @endforelse
                    </tbody>
                </table>
            </x-workspace.table-scroll>

            @if ($advisories->hasPages())
                <div class="table-pagination">{{ $advisories->links() }}</div>
            @endif
        </section>
    </div>
@endsection

@push('scripts')
<script>
    document.querySelectorAll('[data-advisory-draft]').forEach(function (btn) {
        btn.addEventListener('click', function () {
            try {
                const draft = JSON.parse(btn.getAttribute('data-advisory-draft') || '{}');
                const setVal = (id, val) => {
                    const el = document.getElementById(id);
                    if (el && val !== undefined && val !== null) el.value = String(val);
                };
                setVal('advisory_title', draft.title || '');
                setVal('advisory_category', draft.category || 'class_suspension');
                setVal('advisory_severity', draft.severity || 'danger');
                setVal('advisory_message', draft.message || '');
                setVal('advisory_affected_scope', draft.affected_scope || '');
                setVal('advisory_source_label', draft.source_label || 'Barangay Kay-Anlog Hall');
                setVal('advisory_source_url', draft.source_url || '');
                if (draft.duration_hours) setVal('advisory_duration_hours', draft.duration_hours);
                setVal('advisory_is_auto_suggested', draft.trigger_reason ? '1' : '0');
                const titleInput = document.getElementById('advisory_title');
                titleInput?.scrollIntoView({ behavior: 'smooth', block: 'center' });
                titleInput?.focus();
            } catch (e) {}
        });
    });
</script>
@endpush
