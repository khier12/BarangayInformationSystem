<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class ResidentResource extends JsonResource
{
    /**
     * Transform the resident model into an API-ready array.
     *
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $year = $this->created_at?->timezone('Asia/Manila')->format('Y') ?? now('Asia/Manila')->format('Y');
        $residentCode = 'RES-'.$year.'-'.str_pad((string) $this->id, 4, '0', STR_PAD_LEFT);

        return [
            'id' => $this->id,
            'resident_code' => $residentCode,
            'first_name' => $this->first_name,
            'middle_name' => $this->middle_name,
            'last_name' => $this->last_name,
            'full_name' => $this->full_name,
            'birthdate' => $this->birthdate?->toDateString(),
            'age' => $this->birthdate?->age,
            'gender' => $this->gender,
            'civil_status' => $this->civil_status,
            'address' => $this->address,
            'contact_number' => $this->contact_number,
            'is_voter' => (bool) $this->is_voter,
            'household' => $this->whenLoaded('household', function (): ?array {
                if ($this->household === null) {
                    return null;
                }

                return [
                    'id' => $this->household->id,
                    'household_number' => $this->household->household_number,
                    'household_head' => $this->household->household_head,
                    'address' => $this->household->address,
                    'members_count' => $this->household->residents_count
                        ?? ($this->household->relationLoaded('residents') ? $this->household->residents->count() : null),
                ];
            }),
        ];
    }
}
