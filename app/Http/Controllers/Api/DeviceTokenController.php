<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\MobileDeviceToken;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class DeviceTokenController extends Controller
{
    public function store(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'token' => ['required', 'string', 'min:20', 'max:512'],
            'platform' => ['nullable', 'string', 'in:android,ios,web'],
            'device_name' => ['nullable', 'string', 'max:120'],
        ]);

        $token = trim($validated['token']);

        MobileDeviceToken::query()->updateOrCreate(
            ['token' => $token],
            [
                'user_id' => $request->user()->id,
                'platform' => $validated['platform'] ?? 'android',
                'device_name' => filled($validated['device_name'] ?? null)
                    ? trim((string) $validated['device_name'])
                    : null,
                'last_seen_at' => now(),
            ],
        );

        return response()->json([
            'registered' => true,
        ]);
    }

    public function destroy(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'token' => ['required', 'string', 'max:512'],
        ]);

        MobileDeviceToken::query()
            ->where('user_id', $request->user()->id)
            ->where('token', trim($validated['token']))
            ->delete();

        return response()->json([
            'removed' => true,
        ]);
    }
}
