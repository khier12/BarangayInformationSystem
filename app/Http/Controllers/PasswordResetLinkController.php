<?php

namespace App\Http\Controllers;

use App\Http\Requests\ForgotPasswordRequest;
use Illuminate\Http\RedirectResponse;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Password;
use Illuminate\Validation\ValidationException;
use Illuminate\View\View;
use Symfony\Component\Mailer\Exception\TransportExceptionInterface;

class PasswordResetLinkController extends Controller
{
    public function create(): View
    {
        return view('forgot-password');
    }

    public function store(ForgotPasswordRequest $request): RedirectResponse
    {
        try {
            $status = Password::sendResetLink([
                'email' => $request->validated('email'),
            ]);
        } catch (TransportExceptionInterface $exception) {
            Log::warning('Password reset email could not be sent.', [
                'exception' => $exception::class,
            ]);

            throw ValidationException::withMessages([
                'email' => 'The email service is temporarily unavailable. Please try again later or contact the barangay office.',
            ]);
        }

        if ($status !== Password::ResetLinkSent) {
            throw ValidationException::withMessages([
                'email' => match ($status) {
                    Password::InvalidUser => 'This email address is not registered.',
                    Password::ResetThrottled => 'A reset link was recently sent. Please wait before requesting another one.',
                    default => 'We could not send a password reset link. Please try again.',
                },
            ]);
        }

        return back()->with(
            'status',
            'A password reset link has been sent to your email address.',
        );
    }
}
