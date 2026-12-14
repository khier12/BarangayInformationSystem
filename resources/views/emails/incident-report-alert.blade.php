@php
    $logoUrl = $message->embed(public_path('images/Logo_kay-anlog.jpg'));
    $urgencyKey = strtolower(trim($urgencyLevel));
    $urgencyText = match ($urgencyKey) {
        'critical' => 'CRITICAL',
        'high' => 'HIGH',
        'low' => 'LOW',
        default => 'MODERATE',
    };
    $urgencyStyles = match ($urgencyKey) {
        'critical' => ['bg' => '#fee2e2', 'fg' => '#991b1b', 'border' => '#fca5a5'],
        'high' => ['bg' => '#ffedd5', 'fg' => '#9a3412', 'border' => '#fdba74'],
        'low' => ['bg' => '#dcfce7', 'fg' => '#166534', 'border' => '#86efac'],
        default => ['bg' => '#fef3c7', 'fg' => '#92400e', 'border' => '#fcd34d'],
    };
    $preheaderText = $urgencyText.' urgency'
        .($teamLabel ? ' · '.$teamLabel : '')
        .' · '.$categoryLabel.' at '.$location;
@endphp
<x-email.layout
    title="New incident report"
    eyebrow="Duty team dispatch"
    :preheader="$preheaderText"
    :logo-url="$logoUrl"
>
    <p style="margin: 0 0 20px; color: #556658;">A resident has submitted an incident report routed to your team. Review the urgency and field details below so your team can respond promptly.</p>

    <table width="100%" cellpadding="0" cellspacing="0" border="0" aria-label="Incident details" style="margin: 0 0 24px; background-color: #eaf5eb; border: 1px solid #c2e2c7; border-radius: 8px; font-size: 13px; line-height: 1.6; table-layout: fixed;">
        <tr>
            <th class="email-detail-label" scope="row" width="112" align="left" valign="top" style="padding: 16px 12px 8px 16px; color: #556658; font-weight: 400;">Reference</th>
            <td style="padding: 16px 16px 8px 0; color: #276747; font-weight: 700;">{{ $referenceNumber }}</td>
        </tr>
        <tr>
            <th class="email-detail-label" scope="row" align="left" valign="top" style="padding: 0 12px 8px 16px; color: #556658; font-weight: 400;">Urgency</th>
            <td style="padding: 0 16px 8px 0;">
                <span style="display: inline-block; padding: 2px 10px; border-radius: 999px; background-color: {{ $urgencyStyles['bg'] }}; color: {{ $urgencyStyles['fg'] }}; border: 1px solid {{ $urgencyStyles['border'] }}; font-size: 11px; font-weight: 700; letter-spacing: 0.04em;">{{ $urgencyText }}</span>
                @if (filled($urgencyReason))
                    <br><span style="color: #556658; font-size: 12px;">{{ $urgencyReason }}</span>
                @endif
            </td>
        </tr>
        @if (filled($teamLabel))
            <tr>
                <th class="email-detail-label" scope="row" align="left" valign="top" style="padding: 0 12px 8px 16px; color: #556658; font-weight: 400;">Assigned team</th>
                <td style="padding: 0 16px 8px 0; color: #1e3a29; font-weight: 700;">{{ $teamLabel }}</td>
            </tr>
        @endif
        <tr>
            <th class="email-detail-label" scope="row" align="left" valign="top" style="padding: 0 12px 8px 16px; color: #556658; font-weight: 400;">Category</th>
            <td style="padding: 0 16px 8px 0; color: #1e3a29;">{{ $categoryLabel }}</td>
        </tr>
        <tr>
            <th class="email-detail-label" scope="row" align="left" valign="top" style="padding: 0 12px 8px 16px; color: #556658; font-weight: 400;">When</th>
            <td style="padding: 0 16px 8px 0; color: #1e3a29;">{{ $occurredAt }}<br><span style="color: #637263; font-size: 11px;">Philippine time</span></td>
        </tr>
        <tr>
            <th class="email-detail-label" scope="row" align="left" valign="top" style="padding: 0 12px {{ filled($evidenceNote) ? '8px' : '16px' }} 16px; color: #556658; font-weight: 400;">Location</th>
            <td style="padding: 0 16px {{ filled($evidenceNote) ? '8px' : '16px' }} 0; color: #1e3a29; font-weight: 700;">{{ $location }}</td>
        </tr>
        @if (filled($evidenceNote))
            <tr>
                <th class="email-detail-label" scope="row" align="left" valign="top" style="padding: 0 12px 16px 16px; color: #556658; font-weight: 400;">Evidence</th>
                <td style="padding: 0 16px 16px 0; color: #556658;">{{ $evidenceNote }}</td>
            </tr>
        @endif
    </table>

    <h2 style="margin: 0 0 8px; color: #1e3a29; font-size: 16px; line-height: 1.4;">What happened:</h2>
    <p style="margin: 0 0 24px; color: #556658; line-height: 1.65;">{!! nl2br(e($description)) !!}</p>

    @if (filled($sceneSummary) || filled($suggestedFirstAction))
        <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="margin: 0 0 24px;">
            <tr>
                <td style="padding: 16px 18px; background-color: #f6fbf7; border: 1px solid #d5e5d7; border-left: 3px solid #276747; border-radius: 0 8px 8px 0; color: #1e3a29; font-size: 13px; line-height: 1.6;">
                    <p style="margin: 0 0 8px; font-size: 12px; font-weight: 700; text-transform: uppercase; letter-spacing: 0.06em; color: #276747;">
                        AI Field Assessment
                        @if ($photoMatchesReport !== null)
                            &middot; {{ $photoMatchesReport ? 'Photo verified' : 'Check photo match' }}
                        @endif
                    </p>
                    @if (filled($sceneSummary))
                        <p style="margin: 0 0 10px; color: #3d4f41;"><strong>Observed scene:</strong> {{ $sceneSummary }}</p>
                    @endif
                    @if (filled($suggestedFirstAction))
                        <p style="margin: 0{{ filled($matchNote) ? ' 0 8px' : '' }}; color: #1e3a29;"><strong>Suggested first action:</strong> {{ $suggestedFirstAction }}</p>
                    @endif
                    @if (filled($matchNote))
                        <p style="margin: 0; color: #637263; font-size: 12px;">{{ $matchNote }}</p>
                    @endif
                </td>
            </tr>
        </table>
    @endif

    @if ($identityConfidential)
        <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="margin: 0 0 24px;">
            <tr>
                <td style="padding: 16px 18px; background-color: #fff2d5; border-left: 3px solid #74500b; border-radius: 0 8px 8px 0; color: #74500b; font-size: 13px; line-height: 1.6;">
                    <strong>Confidential report</strong><br>
                    The resident requested that their identity remain confidential. Share these details only with the duty team handling the report.
                </td>
            </tr>
        </table>
    @endif

    <p style="margin: 0; padding-top: 20px; border-top: 1px solid #e1e7de; color: #637263; font-size: 12px; line-height: 1.6;">Once your team has responded, coordinate with the Barangay Kay-Anlog admin office using reference <strong>{{ $referenceNumber }}</strong> so the report can be marked resolved and closed. Resident identity and attachments are not included in this email.</p>
</x-email.layout>
