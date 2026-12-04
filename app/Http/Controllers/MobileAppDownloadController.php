<?php

namespace App\Http\Controllers;

use Illuminate\Http\RedirectResponse;
use Symfony\Component\HttpFoundation\BinaryFileResponse;

class MobileAppDownloadController extends Controller
{
    public function __invoke(): BinaryFileResponse|RedirectResponse
    {
        $apkPath = (string) config('mobile_app.apk_path', public_path('downloads/kaconnect.apk'));

        if ($apkPath !== '' && is_file($apkPath)) {
            $version = preg_replace('/[^0-9A-Za-z._-]/', '', (string) config('mobile_app.latest_version', '1.0.0')) ?: '1.0.0';

            return response()->download(
                $apkPath,
                "kaconnect-v{$version}.apk",
                [
                    'Content-Type' => 'application/vnd.android.package-archive',
                    'Cache-Control' => 'public, max-age=300',
                ],
            );
        }

        $fallbackUrl = trim((string) config('mobile_app.download_url', ''));
        if ($fallbackUrl !== '' && ! str_ends_with($fallbackUrl, '/download/android')) {
            return redirect()->away($fallbackUrl);
        }

        abort(404, 'The Kay-Anlog Connect Android APK is not available yet.');
    }
}
