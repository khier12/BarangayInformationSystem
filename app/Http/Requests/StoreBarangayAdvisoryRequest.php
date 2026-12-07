<?php

namespace App\Http\Requests;

use App\Models\BarangayAdvisory;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class StoreBarangayAdvisoryRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->role === 'staff';
    }

    /** @return array<string, mixed> */
    public function rules(): array
    {
        return [
            'title' => ['required', 'string', 'max:160'],
            'category' => ['required', 'string', Rule::in(array_keys(BarangayAdvisory::CATEGORY_LABELS))],
            'severity' => ['required', 'string', Rule::in(BarangayAdvisory::SEVERITIES)],
            'message' => ['required', 'string', 'max:1500'],
            'affected_scope' => ['nullable', 'string', 'max:160'],
            'source_label' => ['nullable', 'string', 'max:120'],
            'source_url' => ['nullable', 'url:https', 'max:500'],
            'duration_hours' => ['nullable', 'integer', 'min:1', 'max:168'],
            'is_auto_suggested' => ['nullable', 'boolean'],
            'send_email_blast' => ['nullable', 'boolean'],
        ];
    }
}
