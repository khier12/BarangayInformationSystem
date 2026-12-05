<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\ForgotPasswordRequest;
use App\Http\Requests\LoginRequest;
use App\Http\Requests\RegisterRequest;
use App\Http\Requests\ResetPasswordRequest;
use App\Http\Requests\VerifyResidentRequest;
use App\Http\Resources\UserResource;
use App\Models\MobileApiToken;
use App\Models\Resident;
use App\Models\User;
use Closure;
use Illuminate\Auth\Events\PasswordReset;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Password;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;
use Symfony\Component\Mailer\Exception\TransportExceptionInterface;

class AuthController extends Controller
{
    public function login(LoginRequest $request): JsonResponse
    {
        $credentials = $request->validated();

        $user = User::query()
            ->where('email', $credentials['email'])
            ->first();

        if ($user === null || ! Hash::check($credentials['password'], $user->password)) {
            throw ValidationException::withMessages([
                'email' => ['The email address or password is incorrect.'],
            ]);
        }

        if ($user->role !== 'resident') {
            return response()->json([
                'message' => 'This mobile app is for Barangay Kay-Anlog residents. Please sign in to the web portal for staff access.',
            ], 403);
        }

        $deviceName = is_string($request->input('device_name'))
            ? $request->input('device_name')
            : 'kaconnect-mobile';

        $issued = MobileApiToken::issueFor($user, $deviceName);

        $this->loadResidentRelations($user);

        return response()->json([
            'message' => 'Signed in successfully.',
            'token' => $issued['plainTextToken'],
            'user' => new UserResource($user),
        ]);
    }

    public function register(RegisterRequest $request): JsonResponse
    {
        $validated = $request->validated();

        $user = DB::transaction(function () use ($validated): User {
            $resident = Resident::findAvailableRegistrationCode($validated['registration_code']);

            if ($resident === null) {
                throw ValidationException::withMessages([
                    'registration_code' => ['The registration code is invalid or expired. Ask barangay staff for a new code.'],
                ]);
            }

            $user = User::create([
                'name' => $resident->full_name,
                'email' => $validated['email'],
                'password' => $validated['password'],
                'role' => 'resident',
                'resident_id' => $resident->id,
            ]);

            $resident->clearRegistrationCode();

            return $user;
        });

        $deviceName = is_string($request->input('device_name'))
            ? $request->input('device_name')
            : 'kaconnect-mobile';

        $issued = MobileApiToken::issueFor($user, $deviceName);
        $this->loadResidentRelations($user);

        return response()->json([
            'message' => 'Account created and verified.',
            'token' => $issued['plainTextToken'],
            'user' => new UserResource($user),
        ], 201);
    }

    public function me(Request $request): JsonResponse
    {
        $user = $request->user();
        $this->loadResidentRelations($user);

        return response()->json([
            'user' => new UserResource($user),
        ]);
    }

    public function verify(VerifyResidentRequest $request): JsonResponse
    {
        $validated = $request->validated();

        $user = DB::transaction(function () use ($request, $validated): User {
            $resident = Resident::findAvailableRegistrationCode($validated['registration_code']);

            if ($resident === null) {
                throw ValidationException::withMessages([
                    'registration_code' => ['The registration code is invalid or expired. Ask barangay staff for a new code.'],
                ]);
            }

            $lockedUser = User::query()->lockForUpdate()->findOrFail($request->user()->id);

            if ($lockedUser->role !== 'resident' || $lockedUser->resident_id !== null) {
                abort(403, 'Your account is already verified.');
            }

            $lockedUser->forceFill([
                'name' => $resident->full_name,
                'resident_id' => $resident->id,
            ])->save();

            $resident->clearRegistrationCode();

            return $lockedUser;
        });

        $this->loadResidentRelations($user);

        return response()->json([
            'message' => 'Your account is now linked to your resident record.',
            'user' => new UserResource($user),
        ]);
    }

    public function updatePassword(Request $request): JsonResponse
    {
        $user = $request->user();

        $validated = $request->validate([
            'current_password' => ['bail', 'required', 'string'],
            'password' => [
                'bail', 'required', 'string', 'min:8', 'max:72', 'confirmed', 'different:current_password',
                function (string $attribute, mixed $value, Closure $fail): void {
                    if (is_string($value) && (strlen($value) > 72 || str_contains($value, "\0"))) {
                        $fail('Please use a shorter password without unsupported characters.');
                    }
                },
            ],
            'password_confirmation' => ['required', 'string'],
        ], [
            'password.confirmed' => 'The new password and confirmation do not match.',
            'password.different' => 'Choose a password different from your current password.',
        ]);

        if (! Hash::check($validated['current_password'], $user->password)) {
            throw ValidationException::withMessages([
                'current_password' => ['Your current password is incorrect.'],
            ]);
        }

        $user->forceFill([
            'password' => Hash::make($validated['password']),
            'remember_token' => Str::random(60),
        ])->save();

        return response()->json([
            'message' => 'Your password has been changed successfully.',
        ]);
    }

    public function forgotPassword(ForgotPasswordRequest $request): JsonResponse
    {
        try {
            $status = Password::sendResetLink([
                'email' => $request->validated('email'),
            ]);
        } catch (TransportExceptionInterface $exception) {
            Log::warning('Mobile API password reset email could not be sent.', [
                'exception' => $exception::class,
            ]);

            throw ValidationException::withMessages([
                'email' => ['The email service is temporarily unavailable. Please try again later or contact the barangay office.'],
            ]);
        }

        if ($status !== Password::ResetLinkSent) {
            throw ValidationException::withMessages([
                'email' => [match ($status) {
                    Password::InvalidUser => 'This email address is not registered.',
                    Password::ResetThrottled => 'A reset link was recently sent. Please wait before requesting another one.',
                    default => 'We could not send a password reset link. Please try again.',
                }],
            ]);
        }

        return response()->json([
            'message' => 'A password reset link has been sent to your email address.',
        ]);
    }

    public function resetPassword(ResetPasswordRequest $request): JsonResponse
    {
        $status = Password::reset(
            $request->safe()->only(['email', 'password', 'password_confirmation', 'token']),
            function (User $user, string $password): void {
                $user->forceFill([
                    'password' => Hash::make($password),
                ])->setRememberToken(Str::random(60));

                $user->save();
                $user->mobileApiTokens()->delete();

                event(new PasswordReset($user));
            },
        );

        if ($status !== Password::PasswordReset) {
            throw ValidationException::withMessages([
                'email' => ['This password reset token is invalid or has expired.'],
            ]);
        }

        return response()->json([
            'message' => 'Your password has been reset. You can now sign in with your new password.',
        ]);
    }

    public function logout(Request $request): JsonResponse
    {
        $token = $request->attributes->get('mobile_api_token');

        if ($token instanceof MobileApiToken) {
            $token->delete();
        }

        return response()->json([
            'message' => 'Signed out successfully.',
        ]);
    }

    private function loadResidentRelations(User $user): void
    {
        $user->load([
            'resident.household' => static fn ($query) => $query->withCount('residents'),
        ]);
    }
}
