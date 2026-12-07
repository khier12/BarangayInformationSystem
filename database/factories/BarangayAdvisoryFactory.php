<?php

namespace Database\Factories;

use App\Models\BarangayAdvisory;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<BarangayAdvisory>
 */
class BarangayAdvisoryFactory extends Factory
{
    public function definition(): array
    {
        return [
            'title' => 'Class Suspension Advisory — Extreme Heat Index',
            'category' => BarangayAdvisory::CATEGORY_CLASS_SUSPENSION,
            'severity' => BarangayAdvisory::SEVERITY_DANGER,
            'message' => 'Classes across all levels in Barangay Kay-Anlog are shifted to modular distance learning due to Danger-level heat index.',
            'affected_scope' => 'All Levels (Public & Private) · Brgy. Kay-Anlog',
            'source_label' => 'Barangay Kay-Anlog Hall',
            'source_url' => null,
            'is_active' => true,
            'is_auto_suggested' => false,
            'published_by' => User::factory(),
            'published_at' => now(),
            'expires_at' => now()->addHours(18),
            'emails_sent_count' => 0,
        ];
    }
}
