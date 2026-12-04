<?php

namespace App\Support;

class PickupPassParser
{
    /**
     * Extract structured identifiers from a typed reference, receipt number, or scanned QR payload.
     *
     * Supported inputs:
     * - KAY-ANLOG-CONNECT|REQ-2026-0015|REQ_ID:15|STATUS:Completed
     * - REQ-2026-0015 / BLT-2026-0015 / #00015
     * - #CERT-0021 / CERT-0021
     * - PayPal / OR receipt numbers (e.g. 6KY472636Y4642201, OR-2026-0001)
     * - Plain numeric IDs
     *
     * @return array{raw: string, request_id: int|null, certificate_id: int|null, numeric_id: int|null}
     */
    public static function parse(string $input): array
    {
        $raw = trim($input);
        $requestId = null;
        $certificateId = null;
        $numericId = null;

        if ($raw === '') {
            return [
                'raw' => '',
                'request_id' => null,
                'certificate_id' => null,
                'numeric_id' => null,
            ];
        }

        if (preg_match('/REQ_ID\s*:\s*(\d+)/i', $raw, $m) === 1) {
            $requestId = (int) $m[1];
        } elseif (preg_match('/\b(?:REQ|BLT)-(?:\d{4}-)?0*(\d+)\b/i', $raw, $m) === 1) {
            $requestId = (int) $m[1];
        }

        if (preg_match('/#?CERT-(?:\d{4}-)?0*(\d+)\b/i', $raw, $m) === 1) {
            $certificateId = (int) $m[1];
        }

        if ($requestId === null && $certificateId === null && preg_match('/\A#?0*(\d{1,9})\z/', $raw, $m) === 1) {
            $numericId = (int) $m[1];
        }

        return [
            'raw' => $raw,
            'request_id' => $requestId > 0 ? $requestId : null,
            'certificate_id' => $certificateId > 0 ? $certificateId : null,
            'numeric_id' => $numericId > 0 ? $numericId : null,
        ];
    }
}
