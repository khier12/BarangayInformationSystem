<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class UserResource extends JsonResource
{
    /**
     * Transform the user model into an API-ready array.
     *
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'email' => $this->email,
            'role' => $this->role,
            'resident_id' => $this->resident_id,
            'is_verified_resident' => $this->role === 'resident' && $this->resident_id !== null,
            'resident' => $this->whenLoaded('resident', fn () => $this->resident ? new ResidentResource($this->resident) : null),
        ];
    }
}
