<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class IncidentReportResource extends JsonResource
{
    /**
     * Transform the incident report into an API-ready array.
     *
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'reference_number' => $this->reference_number,
            'category' => $this->category,
            'category_label' => $this->categoryLabel(),
            'description' => $this->description,
            'location' => $this->location,
            'occurred_at' => $this->occurred_at?->toIso8601String(),
            'keep_identity_confidential' => (bool) $this->keep_identity_confidential,
            'has_evidence' => $this->evidence_path !== null,
            'evidence_original_name' => $this->evidence_original_name,
            'status' => $this->status,
            'suggested_team' => $this->suggested_team,
            'suggested_team_label' => $this->suggestedTeamLabel(),
            'assigned_team' => $this->assigned_team,
            'assigned_team_label' => $this->assignedTeamLabel(),
            'assigned_at' => $this->assigned_at?->toIso8601String(),
            'responding_at' => $this->responding_at?->toIso8601String(),
            'resolved_at' => $this->resolved_at?->toIso8601String(),
            'closed_at' => $this->closed_at?->toIso8601String(),
            'created_at' => $this->created_at?->toIso8601String(),
            'updated_at' => $this->updated_at?->toIso8601String(),
            'updates' => $this->whenLoaded('updates', function (): array {
                return $this->updates->map(fn ($update): array => [
                    'id' => $update->id,
                    'status' => $update->status,
                    'message' => $update->message,
                    'author' => $update->relationLoaded('user') ? $update->user?->name : null,
                    'created_at' => $update->created_at?->toIso8601String(),
                ])->values()->all();
            }),
        ];
    }
}
