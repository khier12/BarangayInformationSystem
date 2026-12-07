@php
    $isAwaitingPayment = $outcome === 'awaiting-payment';
    $isDeclined = $outcome === 'declined';
    $isBlotter = $requestType === 'blotter';
@endphp
BARANGAY KAY-ANLOG
Barangay Information System

Hello {!! $residentName !!},

@if ($isAwaitingPayment)
Your {!! $documentTitle !!} request has been APPROVED and is now ready for payment.
@elseif ($isDeclined)
Your {!! $documentTitle !!} request has been DECLINED by barangay staff.
@elseif ($isBlotter)
Your blotter report has been ACCEPTED and logged for barangay mediation.
@else
Your {!! $documentTitle !!} request has been APPROVED and is ready for pickup.
@endif

Reference: {!! $referenceNumber !!}
{!! $isBlotter ? 'Submission' : 'Document' !!}: {!! $documentTitle !!}
Status: {!! $statusLabel !!}
@if (! $isBlotter && filled($feeLabel))
Document fee: {!! $feeLabel !!}
@endif
@if (filled($certificateControlNumber))
Control no.: #{!! $certificateControlNumber !!}
@endif
@if ($blotterCaseId !== null)
Blotter case: Case #{!! $blotterCaseId !!}
@endif
Reviewed: {!! $reviewedAt !!} (Philippine time)

@if ($isAwaitingPayment)
NEXT STEP: SETTLE YOUR {!! $feeLabel !!} FEE
Open your request in the Kay-Anlog Connect app or web portal to pay online via PayPal, or choose Cash at Window 2 and present your Digital QR Pass.
@elseif ($isDeclined)
REASON FROM BARANGAY STAFF
{!! $responseNote ?: 'Please visit or contact Barangay Kay-Anlog Hall for more details.' !!}

No payment was collected for this request. Once resolved, you may submit a new request anytime.
@elseif ($isBlotter)
NEXT STEP: WATCH FOR MEDIATION UPDATES
Open Kay-Anlog Connect to monitor your hearing schedule and updates from the Lupong Tagapamayapa.
@else
NEXT STEP: CLAIM AT WINDOW 2
Present your Digital QR Pass from Kay-Anlog Connect along with a valid ID when claiming your certificate at Barangay Kay-Anlog Hall.
@endif

@if (! $isDeclined && filled($responseNote))
Message from barangay staff:
{!! $responseNote !!}

@endif
Open your request: {!! $actionUrl !!}

Your community, connected.
An automated message from Barangay Kay-Anlog.
