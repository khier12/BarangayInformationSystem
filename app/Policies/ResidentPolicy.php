<?php

namespace App\Policies;

use App\Models\Resident;
use App\Models\User;

class ResidentPolicy
{
    public function viewAny(User $user): bool
    {
        return $user->role === 'staff';
    }

    public function view(User $user, Resident $resident): bool
    {
        if ($user->role === 'staff') {
            return true;
        }

        return $user->role === 'resident' && $user->resident_id === $resident->id;
    }

    public function create(User $user): bool
    {
        return $user->role === 'staff';
    }

    public function update(User $user, Resident $resident): bool
    {
        return $user->role === 'staff';
    }

    public function delete(User $user, Resident $resident): bool
    {
        return $user->role === 'staff';
    }
}
