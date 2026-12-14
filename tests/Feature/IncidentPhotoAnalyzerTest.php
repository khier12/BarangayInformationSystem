<?php

namespace Tests\Feature;

use App\Jobs\AnalyzeIncidentReportPhoto;
use App\Models\IncidentReport;
use App\Models\Resident;
use App\Models\User;
use App\Support\IncidentAlertRecipients;
use App\Support\IncidentPhotoAnalyzer;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\Request as HttpClientRequest;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Queue;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class IncidentPhotoAnalyzerTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();

        config([
            'services.nvidia.key' => 'nvapi-test-key',
            'services.nvidia.base_url' => 'https://integrate.api.nvidia.com/v1',
            'services.nvidia.vision_model' => 'nvidia/nemotron-3.5-super-vl-120b-a12b',
        ]);
    }

    public function test_resident_photo_submission_dispatches_ai_vision_analysis_and_upgrades_generic_category(): void
    {
        Storage::fake('local');
        Queue::fake([AnalyzeIncidentReportPhoto::class]);

        $resident = Resident::factory()->create();
        $residentUser = User::factory()->create([
            'role' => 'resident',
            'resident_id' => $resident->id,
        ]);

        $this->actingAs($residentUser)
            ->post(route('account.incidents.store'), [
                'location' => 'Purok 3 Main Road, Kay-Anlog',
                'description' => 'Paki check po ito sa kanto, malala na po dito ngayon.',
                'evidence' => UploadedFile::fake()->image('flood-street.jpg', 400, 300),
            ])
            ->assertRedirect();

        $report = IncidentReport::query()->sole();
        $this->assertSame('other', $report->category);
        Queue::assertPushed(AnalyzeIncidentReportPhoto::class, fn (AnalyzeIncidentReportPhoto $job): bool => $job->incidentReportId === $report->id);

        Http::fake([
            'https://integrate.api.nvidia.com/v1/chat/completions' => Http::response([
                'choices' => [[
                    'message' => [
                        'content' => json_encode([
                            'scene_summary' => 'Knee-deep brown floodwater covers a paved residential street next to a clogged roadside drain.',
                            'detected_category' => 'infrastructure',
                            'urgency_level' => 'high',
                            'urgency_reason' => 'Active street flooding poses immediate hazard to commuters and nearby homes.',
                            'recommended_team' => 'maintenance',
                            'photo_matches_report' => true,
                            'match_note' => 'Photo visibly confirms severe street flooding matching the resident concern.',
                            'suggested_first_action' => 'Dispatch Barangay Maintenance with drainage clearing tools and place hazard cones.',
                        ]),
                    ],
                ]],
            ], 200),
        ]);

        (new AnalyzeIncidentReportPhoto($report->id))->handle(
            app(IncidentPhotoAnalyzer::class),
            app(IncidentAlertRecipients::class),
        );

        Http::assertSent(function (HttpClientRequest $request): bool {
            $content = data_get($request->data(), 'messages.0.content');

            return $request->hasHeader('Authorization', 'Bearer nvapi-test-key')
                && data_get($request->data(), 'model') === 'nvidia/nemotron-3.5-super-vl-120b-a12b'
                && is_array($content)
                && str_starts_with((string) data_get($content, '1.image_url.url'), 'data:image/');
        });

        $report->refresh();
        $this->assertSame('infrastructure', $report->category);
        $this->assertSame('maintenance', $report->suggested_team);
        $this->assertNotNull($report->ai_analyzed_at);
        $this->assertSame('high', $report->ai_analysis['urgency_level']);

        $staff = User::factory()->create(['role' => 'staff']);
        $this->actingAs($staff)
            ->get(route('incident-reports.show', $report))
            ->assertOk()
            ->assertSee('AI Visual Inspection')
            ->assertSee('Knee-deep brown floodwater')
            ->assertSee('Urgency: High')
            ->assertSee('Photo matches report');
    }

    public function test_staff_can_trigger_on_demand_photo_analysis_and_residents_are_blocked(): void
    {
        Storage::fake('local');

        $evidencePath = UploadedFile::fake()->image('garbage.jpg', 320, 240)->store('incident-reports', 'local');
        $report = IncidentReport::factory()->create([
            'category' => 'garbage_sanitation',
            'suggested_team' => 'maintenance',
            'location' => 'Near Basketball Court, Purok 2',
            'description' => 'Tambak na basura sa gilid ng kalsada.',
            'evidence_path' => $evidencePath,
            'evidence_original_name' => 'garbage.jpg',
            'evidence_mime' => 'image/jpeg',
            'ai_analysis' => null,
            'ai_analyzed_at' => null,
        ]);

        $residentUser = User::factory()->create([
            'role' => 'resident',
            'resident_id' => $report->resident_id,
        ]);
        $this->actingAs($residentUser)
            ->post(route('incident-reports.analyze-photo', $report))
            ->assertRedirect(route('account'));

        Http::fake([
            'https://integrate.api.nvidia.com/v1/chat/completions' => Http::response([
                'choices' => [[
                    'message' => [
                        'content' => json_encode([
                            'scene_summary' => 'Multiple overflowing black trash bags piled along a residential sidewalk.',
                            'detected_category' => 'garbage_sanitation',
                            'urgency_level' => 'moderate',
                            'urgency_reason' => 'Uncollected waste creates sanitation and odor issues.',
                            'recommended_team' => 'maintenance',
                            'photo_matches_report' => true,
                            'match_note' => 'Photo confirms accumulated garbage pile described in the report.',
                            'suggested_first_action' => 'Schedule immediate barangay sanitation pickup and inspect drainage.',
                        ]),
                    ],
                ]],
            ], 200),
        ]);

        $staff = User::factory()->create(['role' => 'staff']);
        $this->actingAs($staff)
            ->post(route('incident-reports.analyze-photo', $report))
            ->assertRedirect(route('incident-reports.show', $report))
            ->assertSessionHas('success');

        $report->refresh();
        $this->assertNotNull($report->ai_analyzed_at);
        $this->assertSame('moderate', $report->ai_analysis['urgency_level']);
        $this->assertStringContainsString('overflowing black trash bags', $report->ai_analysis['scene_summary']);

        // Inline image preview endpoint works for authorized staff
        $this->actingAs($staff)
            ->get(route('incident-reports.evidence', ['incidentReport' => $report, 'inline' => 1]))
            ->assertOk();
    }

    public function test_staff_analyze_photo_handles_nvidia_rate_limit_gracefully(): void
    {
        Storage::fake('local');

        $evidencePath = UploadedFile::fake()->image('pole.jpg', 320, 240)->store('incident-reports', 'local');
        $report = IncidentReport::factory()->create([
            'evidence_path' => $evidencePath,
            'evidence_original_name' => 'pole.jpg',
            'evidence_mime' => 'image/jpeg',
        ]);

        Http::fake([
            'https://integrate.api.nvidia.com/v1/chat/completions' => Http::response(['detail' => 'Rate limited'], 429),
        ]);

        $staff = User::factory()->create(['role' => 'staff']);
        $this->actingAs($staff)
            ->post(route('incident-reports.analyze-photo', $report))
            ->assertRedirect(route('incident-reports.show', $report))
            ->assertSessionHas('warning');
    }
}
