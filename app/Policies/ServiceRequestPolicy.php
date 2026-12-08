<?php

namespace App\Policies;

use App\Models\ServiceRequest;
use App\Models\User;

class ServiceRequestPolicy
{
    public function viewAny(User $user): bool
    {
        return $user->role === 'staff'
            || ($user->role === 'resident' && $user->resident_id !== null);
    }

    public function view(User $user, ServiceRequest $serviceRequest): bool
    {
        if ($user->role === 'staff') {
            return true;
        }

        return $user->role === 'resident'
            && $user->resident_id !== null
            && $user->resident_id === $serviceRequest->resident_id;
    }

    public function create(User $user): bool
    {
        return $user->role === 'resident' && $user->resident_id !== null;
    }

    public function review(User $user, ServiceRequest $serviceRequest): bool
    {
        return $user->role === 'staff';
    }
}
