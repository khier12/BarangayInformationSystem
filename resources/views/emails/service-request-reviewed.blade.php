@php
    $logoUrl = $message->embed(public_path('images/Logo_kay-anlog.jpg'));
    $isAwaitingPayment = $outcome === 'awaiting-payment';
    $isDeclined = $outcome === 'declined';
    $isBlotter = $requestType === 'blotter';

    $eyebrow = match (true) {
        $isDeclined => 'Request update',
        $isBlotter => 'Blotter update',
        default => 'Request approved',
    };

    $title = match (true) {
        $isAwaitingPayment => 'Ready for payment',
        $isDeclined => 'Request declined',
        $isBlotter => 'Blotter report accepted',
        default => 'Ready for pickup',
    };

    $preheader = match (true) {
        $isAwaitingPayment => "Your {$documentTitle} request ({$referenceNumber}) was approved. Settle {$feeLabel} via PayPal or cash at Window 2.",
        $isDeclined => "Your {$documentTitle} request ({$referenceNumber}) could not be approved. View the note from barangay staff.",
        $isBlotter => "Your blotter report ({$referenceNumber}) has been accepted for barangay mediation.",
        default => "Your {$documentTitle} ({$referenceNumber}) was approved and is ready for pickup at Window 2.",
    };

    $buttonLabel = match (true) {
        $isAwaitingPayment => 'Proceed to payment',
        $isDeclined => 'View request details',
        $isBlotter => 'View blotter status',
        default => 'View request & QR pass',
    };
@endphp
<x-email.layout
    :title="$title"
    :eyebrow="$eyebrow"
    :preheader="$preheader"
    :logo-url="$logoUrl"
>
    <p style="margin: 0 0 14px; font-weight: 700;">Hello {{ $residentName }},</p>

    @if ($isAwaitingPayment)
        <p style="margin: 0 0 22px; color: #556658;">Good news! Barangay Kay-Anlog staff have reviewed and approved your <strong>{{ $documentTitle }}</strong> request. You may now proceed to payment so your official document can be issued.</p>
    @elseif ($isDeclined)
        <p style="margin: 0 0 22px; color: #556658;">After reviewing your <strong>{{ $documentTitle }}</strong> request, Barangay Kay-Anlog staff were unable to approve it at this time. Please see the staff note below for details.</p>
    @elseif ($isBlotter)
        <p style="margin: 0 0 22px; color: #556658;">Your blotter report has been reviewed and accepted by Barangay Kay-Anlog staff. An official Lupong Tagapamayapa record has been opened for mediation.</p>
    @else
        <p style="margin: 0 0 22px; color: #556658;">Good news! Your <strong>{{ $documentTitle }}</strong> request has been approved and issued at no cost. You may now claim your document at Barangay Kay-Anlog Hall.</p>
    @endif

    <table width="100%" cellpadding="0" cellspacing="0" border="0" aria-label="Request summary" style="margin: 0 0 24px; background-color: {{ $isDeclined ? '#fdf2f2' : '#eaf5eb' }}; border: 1px solid {{ $isDeclined ? '#eed0ce' : '#c2e2c7' }}; border-radius: 8px; font-size: 13px; line-height: 1.6; table-layout: fixed;">
        <tr>
            <th class="email-detail-label" scope="row" width="116" align="left" valign="top" style="padding: 16px 12px 8px 16px; color: #556658; font-weight: 400;">Reference</th>
            <td style="padding: 16px 16px 8px 0; color: {{ $isDeclined ? '#a32828' : '#276747' }}; font-weight: 700;">{{ $referenceNumber }}</td>
        </tr>
        <tr>
            <th class="email-detail-label" scope="row" align="left" valign="top" style="padding: 0 12px 8px 16px; color: #556658; font-weight: 400;">{{ $isBlotter ? 'Submission' : 'Document' }}</th>
            <td style="padding: 0 16px 8px 0; color: #1e3a29; font-weight: 700;">{{ $documentTitle }}</td>
        </tr>
        <tr>
            <th class="email-detail-label" scope="row" align="left" valign="top" style="padding: 0 12px 8px 16px; color: #556658; font-weight: 400;">Status</th>
            <td style="padding: 0 16px 8px 0; color: {{ $isDeclined ? '#a32828' : '#276747' }}; font-weight: 700;">{{ $statusLabel }}</td>
        </tr>
        @if (! $isBlotter && filled($feeLabel))
            <tr>
                <th class="email-detail-label" scope="row" align="left" valign="top" style="padding: 0 12px 8px 16px; color: #556658; font-weight: 400;">Document fee</th>
                <td style="padding: 0 16px 8px 0; color: #1e3a29; font-weight: 700;">{{ $feeLabel }}</td>
            </tr>
        @endif
        @if (filled($certificateControlNumber))
            <tr>
                <th class="email-detail-label" scope="row" align="left" valign="top" style="padding: 0 12px 8px 16px; color: #556658; font-weight: 400;">Control no.</th>
                <td style="padding: 0 16px 8px 0; color: #1e3a29; font-weight: 700;">#{{ $certificateControlNumber }}</td>
            </tr>
        @endif
        @if ($blotterCaseId !== null)
            <tr>
                <th class="email-detail-label" scope="row" align="left" valign="top" style="padding: 0 12px 8px 16px; color: #556658; font-weight: 400;">Blotter case</th>
                <td style="padding: 0 16px 8px 0; color: #1e3a29; font-weight: 700;">Case #{{ $blotterCaseId }}</td>
            </tr>
        @endif
        <tr>
            <th class="email-detail-label" scope="row" align="left" valign="top" style="padding: 0 12px 16px 16px; color: #556658; font-weight: 400;">Reviewed</th>
            <td style="padding: 0 16px 16px 0; color: #1e3a29;">{{ $reviewedAt }}<br><span style="color: #637263; font-size: 11px;">Philippine time</span></td>
        </tr>
    </table>

    @if ($isAwaitingPayment)
        <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="margin: 0 0 22px;">
            <tr>
                <td style="padding: 16px 18px; background-color: #eaf5eb; border-left: 3px solid #276747; border-radius: 0 8px 8px 0; color: #1e3a29; font-size: 13px; line-height: 1.6;">
                    <strong>Next step: Settle your {{ $feeLabel }} fee</strong><br>
                    Open your request in the Kay-Anlog Connect app or web portal to pay online via PayPal, or choose Cash at Window 2 and present your Digital QR Pass.
                </td>
            </tr>
        </table>
    @elseif ($isDeclined)
        <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="margin: 0 0 22px;">
            <tr>
                <td style="padding: 16px 18px; background-color: #fdf2f2; border-left: 3px solid #a32828; border-radius: 0 8px 8px 0; color: #7f1d1d; font-size: 13px; line-height: 1.6;">
                    <strong>Reason from barangay staff</strong><br>
                    {!! nl2br(e($responseNote ?: 'Please visit or contact Barangay Kay-Anlog Hall for more details.')) !!}
                </td>
            </tr>
        </table>
        <p style="margin: 0 0 20px; color: #556658; font-size: 13px;">No payment was collected for this request. Once the concern above is addressed, you may submit a new request anytime.</p>
    @elseif ($isBlotter)
        <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="margin: 0 0 22px;">
            <tr>
                <td style="padding: 16px 18px; background-color: #eaf5eb; border-left: 3px solid #276747; border-radius: 0 8px 8px 0; color: #1e3a29; font-size: 13px; line-height: 1.6;">
                    <strong>Next step: Watch for mediation updates</strong><br>
                    Open Kay-Anlog Connect to monitor your hearing schedule and official updates from the Lupong Tagapamayapa.
                </td>
            </tr>
        </table>
    @else
        <table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="margin: 0 0 22px;">
            <tr>
                <td style="padding: 16px 18px; background-color: #eaf5eb; border-left: 3px solid #276747; border-radius: 0 8px 8px 0; color: #1e3a29; font-size: 13px; line-height: 1.6;">
                    <strong>Next step: Claim at Window 2</strong><br>
                    Present your Digital QR Pass from Kay-Anlog Connect along with a valid ID when claiming your certificate at Barangay Kay-Anlog Hall.
                </td>
            </tr>
        </table>
    @endif

    @if (! $isDeclined && filled($responseNote))
        <h2 style="margin: 0 0 8px; color: #1e3a29; font-size: 15px; line-height: 1.4;">Message from barangay staff:</h2>
        <p style="margin: 0 0 22px; color: #556658; font-size: 14px;">{!! nl2br(e($responseNote)) !!}</p>
    @endif

    <x-email.button :href="$actionUrl">{{ $buttonLabel }}</x-email.button>

    <p style="margin: 0; padding-top: 20px; border-top: 1px solid #e1e7de; color: #637263; font-size: 12px;">You can also check live status updates anytime inside the <strong>Kay-Anlog Connect</strong> mobile app or web portal using reference <strong>{{ $referenceNumber }}</strong>.</p>
</x-email.layout>
