<?php

namespace App\Policies;

use App\Models\IncidentReport;
use App\Models\User;

class IncidentReportPolicy
{
    public function viewAny(User $user): bool
    {
        return $user->role === 'staff'
            || ($user->role === 'resident' && $user->resident_id !== null);
    }

    public function view(User $user, IncidentReport $incidentReport): bool
    {
        if ($user->role === 'staff') {
            return true;
        }

        return $user->role === 'resident'
            && $user->resident_id !== null
            && $user->resident_id === $incidentReport->resident_id;
    }

    public function create(User $user): bool
    {
        return $user->role === 'resident' && $user->resident_id !== null;
    }

    public function update(User $user, IncidentReport $incidentReport): bool
    {
        if ($user->role !== 'staff') {
            return false;
        }

        return $incidentReport->assigned_to === null
            || $incidentReport->assigned_to === $user->id;
    }

    public function viewIdentity(User $user, IncidentReport $incidentReport): bool
    {
        if ($user->role !== 'staff') {
            return false;
        }

        return ! $incidentReport->keep_identity_confidential
            || $incidentReport->assigned_to === $user->id;
    }
}
