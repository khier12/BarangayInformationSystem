<?php

namespace Tests\Feature;

use App\Http\PhilSms;
use App\Jobs\SendIncidentReportAlert;
use App\Mail\IncidentReportAlert;
use App\Models\Blotter;
use App\Models\IncidentReport;
use App\Models\MobileApiToken;
use App\Models\Resident;
use App\Models\ServiceRequest;
use App\Models\User;
use App\Support\IncidentAlertRecipients;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\Request;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Facades\Queue;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class IncidentReportTest extends TestCase
{
    use RefreshDatabase;

    public function test_resident_dashboard_counts_only_own_activity_and_active_reports_filter_matches(): void
    {
        $resident = Resident::factory()->create();
        $this->actingAs(User::factory()->resident()->create(['resident_id' => $resident->id]));
        ServiceRequest::factory()->for($resident)->count(2)->create();
        ServiceRequest::factory()->for($resident)->create(['status' => ServiceRequest::STATUS_COMPLETED]);
        ServiceRequest::factory()->create();

        $submitted = IncidentReport::factory()->for($resident)->create(['status' => IncidentReport::STATUS_SUBMITTED]);
        $assigned = IncidentReport::factory()->for($resident)->create(['status' => IncidentReport::STATUS_ASSIGNED]);
        $responding = IncidentReport::factory()->for($resident)->create(['status' => IncidentReport::STATUS_RESPONDING]);
        $resolved = IncidentReport::factory()->for($resident)->create(['status' => IncidentReport::STATUS_RESOLVED]);
        $otherResidentReport = IncidentReport::factory()->create();

        $dashboard = $this->get(route('account'))->assertOk()
            ->assertSee('Your activity in progress')
            ->assertSee(route('account.requests.index', ['status' => 'Pending']), false)
            ->assertSee(route('account.incidents.index', ['status' => 'Active']), false);

        $this->assertSame(['total' => 3, 'pending' => 2, 'awaiting_payment' => 0, 'completed' => 1, 'declined' => 0], $dashboard->viewData('requestCounts'));
        $this->assertSame(['total' => 4, 'active' => 3], $dashboard->viewData('incidentCounts'));

        $activeReports = $this->get(route('account.incidents.index', ['status' => 'Active']))->assertOk()
            ->assertSee($submitted->reference_number)
            ->assertSee($assigned->reference_number)
            ->assertSee($responding->reference_number)
            ->assertDontSee($resolved->reference_number)
            ->assertDontSee($otherResidentReport->reference_number);

        $this->assertSame(3, $activeReports->viewData('reports')->total());
    }

    public function test_verified_resident_can_submit_and_track_an_incident_without_creating_a_blotter(): void
    {
        Queue::fake();
        config()->set('incident_reports.alerts.tanod.phone', null);
        config()->set('incident_reports.alerts.tanod.email', null);
        $resident = Resident::factory()->create();
        $this->actingAs(User::factory()->resident()->create(['resident_id' => $resident->id]));
        $occurredAt = now('Asia/Manila')->subHour()->format('Y-m-d\TH:i');

        $this->get(route('account'))->assertOk()->assertSee('Report an incident');
        $this->get(route('account.incidents.create'))
            ->assertOk()
            ->assertDontSee('Choose the closest category')
            ->assertSee('assigned automatically from your report');
        $this->post(route('account.incidents.store'), [
            'category' => 'noise_complaint',
            'description' => 'Loud music has continued near our house after midnight.',
            'location' => 'Purok 3',
            'occurred_at' => $occurredAt,
            'keep_identity_confidential' => '1',
        ])->assertRedirect();

        $report = IncidentReport::query()->firstOrFail();
        $this->assertSame($resident->id, $report->resident_id);
        $this->assertMatchesRegularExpression('/\AINC-\d{4}-\d{6}\z/', $report->reference_number);
        $this->assertSame(IncidentReport::STATUS_SUBMITTED, $report->status);
        $this->assertSame('tanod', $report->suggested_team);
        $this->assertTrue($report->keep_identity_confidential);
        $this->assertSame($occurredAt, $report->occurred_at->timezone('Asia/Manila')->format('Y-m-d\TH:i'));
        $this->assertSame(1, $report->updates()->count());
        $this->assertSame(0, Blotter::query()->count());
        $this->get(route('account'))->assertOk()->assertSee($report->reference_number);
        $this->get(route('account.incidents.index'))->assertOk()->assertSee($report->reference_number);
        $this->get(route('account.incidents.show', $report))->assertOk()->assertSee('Report received for staff review.');
        Queue::assertNothingPushed();
    }

    public function test_incident_submission_validates_category_date_and_description(): void
    {
        $resident = Resident::factory()->create();
        $this->actingAs(User::factory()->resident()->create(['resident_id' => $resident->id]));

        $this->post(route('account.incidents.store'), [
            'category' => 'unknown',
            'description' => 'Short',
            'location' => '',
            'occurred_at' => now('Asia/Manila')->addDay()->format('Y-m-d\TH:i'),
        ])->assertSessionHasErrors(['category', 'description', 'location', 'occurred_at']);
        $this->assertSame(0, IncidentReport::query()->count());
    }

    public function test_resident_can_submit_essential_incident_details_without_entering_a_date(): void
    {
        $this->freezeTime();
        Queue::fake();
        config()->set('incident_reports.alerts.tanod.phone', null);
        config()->set('incident_reports.alerts.tanod.email', null);
        $resident = Resident::factory()->create();
        $this->actingAs(User::factory()->resident()->create(['resident_id' => $resident->id]));

        $this->get(route('account.incidents.create'))
            ->assertOk()
            ->assertSee('Add date, photo, or privacy preference');
        $this->post(route('account.incidents.store'), [
            'category' => 'noise_complaint',
            'description' => 'Loud music has continued near our home.',
            'location' => 'Purok 3',
        ])->assertRedirect();

        $this->assertSame(now()->toDateTimeString(), IncidentReport::query()->sole()->occurred_at->toDateTimeString());
    }

    public function test_confidential_identity_and_evidence_are_limited_to_owner_and_assigned_staff(): void
    {
        Storage::fake('local');
        $resident = Resident::factory()->create(['first_name' => 'Confidential', 'middle_name' => null, 'last_name' => 'Resident']);
        $owner = User::factory()->resident()->create(['resident_id' => $resident->id]);
        $otherResident = User::factory()->resident()->create(['resident_id' => Resident::factory()->create()->id]);
        $staff = User::factory()->create();
        $otherStaff = User::factory()->create();
        $this->actingAs($owner)->post(route('account.incidents.store'), [
            'category' => 'suspicious_activity',
            'description' => 'Someone has been checking doors along our street at night.',
            'location' => 'Purok 2',
            'occurred_at' => now('Asia/Manila')->subHour()->format('Y-m-d\TH:i'),
            'keep_identity_confidential' => '1',
            'evidence' => UploadedFile::fake()->image('scene.jpg'),
        ])->assertRedirect();
        $report = IncidentReport::query()->firstOrFail();
        Storage::disk('local')->assertExists($report->evidence_path);

        $this->actingAs($otherResident)->get(route('account.incidents.show', $report))->assertNotFound();
        $this->get(route('incident-reports.evidence', $report))->assertNotFound();
        $this->actingAs($staff)->get(route('incident-reports.index'))->assertOk()->assertDontSee('Confidential Resident');
        $this->get(route('incident-reports.show', $report))->assertOk()->assertDontSee('Confidential Resident')->assertDontSee('Download scene.jpg');
        $this->get(route('incident-reports.evidence', $report))->assertNotFound();

        $this->post(route('incident-reports.update', $report), ['action' => 'accept', 'team' => 'leadership'])
            ->assertRedirect(route('incident-reports.show', $report));
        $this->assertSame($staff->id, $report->fresh()->assigned_to);
        $this->get(route('incident-reports.show', $report))->assertOk()->assertSee('Confidential Resident');
        $this->get(route('incident-reports.evidence', $report))->assertOk();
        $this->actingAs($otherStaff)->get(route('incident-reports.show', $report))->assertOk()->assertDontSee('Confidential Resident');
        $this->get(route('incident-reports.evidence', $report))->assertNotFound();
        $this->postJson(route('incident-reports.update', $report), ['action' => 'advance', 'message' => 'We are looking into the reported activity.'])
            ->assertForbidden();
        $this->actingAs($owner)->get(route('account.incidents.show', $report))->assertOk()->assertSee('Barangay Captain / Authorized Staff');
        $this->get(route('incident-reports.evidence', $report))->assertOk();
    }

    public function test_assigned_staff_can_advance_each_status_without_writing_a_message(): void
    {
        $report = IncidentReport::factory()->create();
        $report->updates()->create(['status' => IncidentReport::STATUS_SUBMITTED, 'message' => 'Report received for staff review.']);
        $staff = User::factory()->create();
        $this->actingAs($staff);

        $this->post(route('incident-reports.update', $report), ['action' => 'accept', 'team' => 'tanod'])
            ->assertSessionHas('success');
        $this->assertSame(IncidentReport::STATUS_ASSIGNED, $report->fresh()->status);
        $this->get(route('incident-reports.show', $report))
            ->assertOk()
            ->assertSee('Add a closing note or change team')
            ->assertSee('Resolve &amp; close', false);

        foreach ([
            'Responding' => 'Barangay staff are responding to your report.',
            'Resolved' => 'Barangay staff marked your report as resolved.',
            'Closed' => 'Your report has been closed.',
        ] as $status => $defaultMessage) {
            $this->post(route('incident-reports.update', $report), ['action' => 'advance'])
                ->assertSessionHas('success');
            $this->assertSame($status, $report->fresh()->status);
            $this->assertSame($defaultMessage, $report->updates()->reorder()->latest('id')->firstOrFail()->message);
        }

        $this->assertSame(5, $report->updates()->count());
        $this->assertNotNull($report->fresh()->closed_at);
        $this->assertSame(0, Blotter::query()->count());
        $this->post(route('incident-reports.update', $report), [
            'action' => 'advance', 'message' => 'Another update after this report was closed.',
        ])->assertSessionHas('warning');
    }

    public function test_staff_can_add_a_short_custom_status_message_for_the_resident(): void
    {
        $staff = User::factory()->create();
        $report = IncidentReport::factory()->create([
            'status' => IncidentReport::STATUS_ASSIGNED,
            'assigned_team' => 'tanod',
            'assigned_to' => $staff->id,
        ]);
        $this->actingAs($staff)->post(route('incident-reports.update', $report), [
            'action' => 'advance',
            'message' => 'On it',
        ])->assertSessionHas('success');

        $this->assertSame('On it', $report->updates()->sole()->message);
        $this->actingAs(User::factory()->resident()->create(['resident_id' => $report->resident_id]))
            ->get(route('account.incidents.show', $report))
            ->assertOk()
            ->assertSee('On it');
    }

    public function test_configured_team_alert_includes_report_details_without_the_residents_identity(): void
    {
        Queue::fake();
        Mail::fake();
        Http::fake(['https://dashboard.philsms.com/api/v3/sms/send' => Http::response(['status' => 'success'])]);
        config()->set('services.philsms.url', 'https://dashboard.philsms.com/api/v3');
        config()->set('services.philsms.token', 'test-token');
        config()->set('services.philsms.sender_id', 'Barangay');
        config()->set('incident_reports.alerts.tanod.phone', '09912197679');
        config()->set('incident_reports.alerts.tanod.email', 'duty@example.com');
        $resident = Resident::factory()->create([
            'first_name' => 'Jannyca',
            'middle_name' => null,
            'last_name' => 'Ilaida',
            'contact_number' => '09171234567',
        ]);
        $this->actingAs(User::factory()->resident()->create(['resident_id' => $resident->id]));

        $this->post(route('account.incidents.store'), [
            'category' => 'noise_complaint',
            'description' => 'Loud music near the court. Jannyca Ilaida can be reached at 09171234567.',
            'location' => 'Purok 3, near the court',
            'occurred_at' => now('Asia/Manila')->subHour()->format('Y-m-d\TH:i'),
            'keep_identity_confidential' => '1',
        ])->assertRedirect();
        $report = IncidentReport::query()->firstOrFail();
        Queue::assertPushed(SendIncidentReportAlert::class, fn (SendIncidentReportAlert $job): bool => $job->connection === 'deferred');

        (new SendIncidentReportAlert($report->id))->handle(app(PhilSms::class), app(IncidentAlertRecipients::class));
        $this->assertSame('submitted', $report->fresh()->alert_sms_status);
        $this->assertSame('submitted', $report->fresh()->alert_email_status);
        Http::assertSent(fn (Request $request): bool => $request['recipient'] === '639912197679'
            && str_contains($request['message'], $report->reference_number)
            && str_contains($request['message'], 'Purok 3, near the court')
            && str_contains($request['message'], 'Loud music near the court.')
            && str_contains($request['message'], $report->occurred_at->timezone('Asia/Manila')->format('M j, Y g:i A'))
            && ! str_contains($request['message'], 'Jannyca Ilaida')
            && ! str_contains($request['message'], '09171234567'));
        Mail::assertSent(IncidentReportAlert::class, fn (IncidentReportAlert $mail): bool => $mail->referenceNumber === $report->reference_number
            && $mail->location === 'Purok 3, near the court'
            && str_contains($mail->description, 'Loud music near the court.')
            && ! str_contains($mail->description, 'Jannyca Ilaida')
            && ! str_contains($mail->description, '09171234567')
            && $mail->identityConfidential
            && str_contains($mail->render(), 'What happened:'));

        $this->actingAs(User::factory()->create())
            ->get(route('incident-reports.show', $report))
            ->assertOk()
            ->assertSee('Handle this report')
            ->assertDontSee('Status history')
            ->assertDontSee('Duty alerts');
    }

    public function test_alert_is_attempted_after_submission_without_a_queue_worker(): void
    {
        Mail::fake();
        Http::fake(['https://dashboard.philsms.com/api/v3/sms/send' => Http::response(['status' => 'success'])]);
        config()->set('services.philsms.url', 'https://dashboard.philsms.com/api/v3');
        config()->set('services.philsms.token', 'test-token');
        config()->set('services.philsms.sender_id', 'Barangay');
        config()->set('incident_reports.alerts.tanod.phone', '09912197679');
        config()->set('incident_reports.alerts.tanod.email', 'duty@example.com');
        $resident = Resident::factory()->create(['contact_number' => '09171234567']);
        $this->actingAs(User::factory()->resident()->create(['resident_id' => $resident->id]));

        $this->post(route('account.incidents.store'), [
            'category' => 'noise_complaint',
            'description' => "There is loud music on our street. {$resident->full_name} can be reached at {$resident->contact_number}.",
            'location' => "Purok 3, near {$resident->full_name}'s house",
            'occurred_at' => now('Asia/Manila')->subHour()->format('Y-m-d\TH:i'),
        ])->assertRedirect();

        $report = IncidentReport::query()->firstOrFail();
        $this->assertSame('submitted', $report->fresh()->alert_sms_status);
        $this->assertSame('submitted', $report->fresh()->alert_email_status);
        Http::assertSent(fn (Request $request): bool => str_contains($request['message'], 'There is loud music on our street.')
            && ! str_contains($request['message'], $resident->full_name)
            && ! str_contains($request['message'], $resident->contact_number));
        Mail::assertSent(IncidentReportAlert::class, fn (IncidentReportAlert $mail): bool => ! str_contains($mail->location, $resident->full_name)
            && ! str_contains($mail->description, $resident->full_name)
            && ! str_contains($mail->description, $resident->contact_number));
    }

    public function test_unverified_resident_and_staff_cannot_submit_incident_reports(): void
    {
        $this->get(route('account.incidents.create'))->assertRedirect(route('login'));
        $this->actingAs(User::factory()->resident()->create())
            ->get(route('account.incidents.create'))->assertRedirect(route('account'));
        $this->postJson(route('account.incidents.store'), [])->assertForbidden();
        $this->actingAs(User::factory()->create())
            ->get(route('account.incidents.create'))->assertRedirect(route('dashboard'));
        $this->assertSame(0, IncidentReport::query()->count());
    }

    public function test_staff_can_fast_track_incident_reports_with_accept_and_respond_or_one_click_close(): void
    {
        $staff = User::factory()->create();
        $otherStaff = User::factory()->create();

        // 1. Two-click flow: Submitted -> Responding -> Closed
        $report = IncidentReport::factory()->create([
            'category' => 'noise_complaint',
            'suggested_team' => 'tanod',
            'status' => IncidentReport::STATUS_SUBMITTED,
        ]);

        $this->actingAs($staff)
            ->get(route('incident-reports.show', $report))
            ->assertOk()
            ->assertSee('Resolve &amp; close', false)
            ->assertDontSee('Assign only');

        $this->actingAs($staff)
            ->post(route('incident-reports.update', $report), ['action' => 'respond'])
            ->assertRedirect(route('incident-reports.show', $report))
            ->assertSessionHas('success');

        $report->refresh();
        $this->assertSame(IncidentReport::STATUS_RESPONDING, $report->status);
        $this->assertSame('tanod', $report->assigned_team);
        $this->assertSame($staff->id, $report->assigned_to);
        $this->assertNotNull($report->assigned_at);
        $this->assertNotNull($report->responding_at);

        // Other staff still cannot close a report assigned to someone else
        $this->actingAs($otherStaff)
            ->post(route('incident-reports.update', $report), ['action' => 'close'])
            ->assertForbidden();

        // Resolve & close in 1 click directly from Responding
        $this->actingAs($staff)
            ->post(route('incident-reports.update', $report), [
                'action' => 'close',
                'message' => 'Tanod visited and the noise stopped.',
            ])
            ->assertRedirect(route('incident-reports.show', $report))
            ->assertSessionHas('success');

        $report->refresh();
        $this->assertSame(IncidentReport::STATUS_CLOSED, $report->status);
        $this->assertNotNull($report->resolved_at);
        $this->assertNotNull($report->closed_at);
        $this->assertSame('Tanod visited and the noise stopped.', $report->updates()->reorder()->latest('id')->firstOrFail()->message);

        // 2. One-click flow: Submitted -> Closed directly
        $quickReport = IncidentReport::factory()->create([
            'category' => 'illegal_parking',
            'suggested_team' => 'tanod',
            'status' => IncidentReport::STATUS_SUBMITTED,
        ]);

        $this->actingAs($staff)
            ->post(route('incident-reports.update', $quickReport), ['action' => 'close'])
            ->assertRedirect(route('incident-reports.show', $quickReport))
            ->assertSessionHas('success');

        $quickReport->refresh();
        $this->assertSame(IncidentReport::STATUS_CLOSED, $quickReport->status);
        $this->assertSame($staff->id, $quickReport->assigned_to);
        $this->assertNotNull($quickReport->closed_at);
    }

    public function test_incident_reports_auto_categorize_bilingual_descriptions_without_manual_category(): void
    {
        Queue::fake();
        config()->set('incident_reports.alerts.tanod.phone', null);
        config()->set('incident_reports.alerts.tanod.email', null);
        config()->set('incident_reports.alerts.maintenance.phone', null);
        config()->set('incident_reports.alerts.maintenance.email', null);

        // Unit verification across Tagalog, Taglish & English descriptions
        $this->assertSame('noise_complaint', IncidentReport::inferCategory('Sobrang ingay ng videoke sa kanto alas-dose na ng gabi'));
        $this->assertSame('infrastructure', IncidentReport::inferCategory('Pundido yung poste ng ilaw malapit sa basketball court'));
        $this->assertSame('garbage_sanitation', IncidentReport::inferCategory('Tambak na basura sa baradong kanal at mabaho na'));
        $this->assertSame('illegal_parking', IncidentReport::inferCategory('May nakaharang na nakaparada sa daan ng Purok 4'));
        $this->assertSame('domestic_disturbance', IncidentReport::inferCategory('May away mag-asawa at binubugbog sa loob ng bahay'));
        $this->assertSame('suspicious_activity', IncidentReport::inferCategory('May kahina-hinala na magnanakaw at akyat-bahay kagabi'));
        $this->assertSame('public_disturbance', IncidentReport::inferCategory('May nag-aaway at rambol ng mga lasing sa kalsada'));
        $this->assertSame('other', IncidentReport::inferCategory('May katanungan po kami tungkol sa schedule ng barangay'));

        // End-to-end Web submission WITHOUT category field
        $resident = Resident::factory()->create();
        $user = User::factory()->resident()->create(['resident_id' => $resident->id]);

        $this->actingAs($user)
            ->post(route('account.incidents.store'), [
                'location' => 'Purok 4, Ilang-Ilang St.',
                'description' => 'Pundido na po yung poste ng ilaw sa kanto at madilim tuwing gabi.',
            ])
            ->assertRedirect();

        $webReport = IncidentReport::query()->latest('id')->firstOrFail();
        $this->assertSame('infrastructure', $webReport->category);
        $this->assertSame('maintenance', $webReport->suggested_team);

        // End-to-end Mobile API submission WITHOUT category field
        $token = MobileApiToken::issueFor($user, 'Android AutoCat Test')['plainTextToken'];
        $this->withToken($token)
            ->postJson('/api/v1/incidents', [
                'location' => 'Purok 2',
                'description' => 'Sobrang lakas ng videoke at inuman dito hanggang madaling araw.',
                'keep_identity_confidential' => true,
            ])
            ->assertCreated()
            ->assertJsonPath('incident.category', 'noise_complaint')
            ->assertJsonPath('incident.category_label', 'Noise Complaint')
            ->assertJsonPath('incident.suggested_team', 'tanod');
    }
}
