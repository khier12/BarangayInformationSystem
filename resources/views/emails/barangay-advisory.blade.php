<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>{{ $title }} | Barangay Kay-Anlog</title>
</head>
<body style="margin:0;padding:24px;background:#f8faf7;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,sans-serif;color:#1e3a29;">
    @php
        $badgeBg = match ($severity) {
            'danger' => '#fdf2f2',
            'warning' => '#fff2d5',
            default => '#e8f0fa',
        };
        $badgeFg = match ($severity) {
            'danger' => '#a32828',
            'warning' => '#74500b',
            default => '#285881',
        };
    @endphp
    <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="max-width:580px;margin:0 auto;background:#ffffff;border:1px solid #e1e7de;border-radius:16px;overflow:hidden;">
        <tr>
            <td style="background:#0c302a;padding:22px 24px;color:#ffffff;">
                <p style="margin:0 0 6px;font-size:11px;font-weight:700;letter-spacing:1.2px;text-transform:uppercase;color:#bed7ca;">Barangay Kay-Anlog · Official Civic Advisory</p>
                <h1 style="margin:0;font-size:20px;line-height:1.3;color:#ffffff;">{{ $title }}</h1>
            </td>
        </tr>
        <tr>
            <td style="padding:24px;">
                <p style="margin:0 0 14px;">
                    <span style="display:inline-block;padding:4px 10px;border-radius:999px;font-size:12px;font-weight:700;background:{{ $badgeBg }};color:{{ $badgeFg }};">{{ $severityLabel }} · {{ $categoryLabel }}</span>
                </p>
                <p style="margin:0 0 14px;font-size:14px;line-height:1.6;color:#556658;">Magandang araw, <strong style="color:#1e3a29;">{{ $residentName }}</strong>,</p>
                <div style="background:#f8faf7;border:1px solid #e1e7de;border-radius:12px;padding:16px;margin:0 0 18px;font-size:14px;line-height:1.65;color:#1e3a29;">
                    {!! nl2br(e($bodyMessage)) !!}
                </div>
                <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="font-size:13px;color:#556658;margin-bottom:20px;">
                    @if ($affectedScope)
                        <tr><td style="padding:4px 0;width:130px;">Affected Area:</td><td style="padding:4px 0;color:#1e3a29;font-weight:600;">{{ $affectedScope }}</td></tr>
                    @endif
                    @if ($sourceLabel)
                        <tr><td style="padding:4px 0;">Source:</td><td style="padding:4px 0;color:#1e3a29;font-weight:600;">{{ $sourceLabel }}</td></tr>
                    @endif
                    <tr><td style="padding:4px 0;">Published:</td><td style="padding:4px 0;color:#1e3a29;font-weight:600;">{{ $publishedAt }} (PHT)</td></tr>
                </table>
                <a href="{{ $portalUrl }}" style="display:inline-block;padding:12px 20px;background:#276747;color:#ffffff;text-decoration:none;font-size:14px;font-weight:700;border-radius:10px;">Open Kay-Anlog Connect</a>
            </td>
        </tr>
        <tr>
            <td style="padding:14px 24px;background:#f3f7f1;border-top:1px solid #e1e7de;font-size:12px;color:#556658;">
                Barangay Hall, Kay-Anlog, Calamba City, Laguna · Official Resident Civic Alert
            </td>
        </tr>
    </table>
</body>
</html>
