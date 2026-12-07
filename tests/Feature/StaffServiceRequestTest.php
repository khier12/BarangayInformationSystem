<?php

namespace Tests\Feature;

use App\Mail\ServiceRequestReviewedMail;
use App\Models\Blotter;
use App\Models\Certificate;
use App\Models\Resident;
use App\Models\ServiceRequest;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Mail;
use Tests\TestCase;

class StaffServiceRequestTest extends TestCase
{
    use RefreshDatabase;

    public function test_staff_request_list_shows_status_counts_and_appropriate_actions(): void
    {
        $resident = Resident::factory()->create();
        ServiceRequest::factory()->for($resident)->count(2)->create();
        ServiceRequest::factory()->for($resident)->create(['status' => ServiceRequest::STATUS_COMPLETED]);
        $this->actingAs(User::factory()->create());

        $this->get(route('service-requests.index'))
            ->assertOk()
            ->assertViewHas('statusCounts', [
                ServiceRequest::STATUS_PENDING => 2,
                ServiceRequest::STATUS_AWAITING_PAYMENT => 0,
                ServiceRequest::STATUS_COMPLETED => 1,
                ServiceRequest::STATUS_DECLINED => 0,
            ])
            ->assertSee('Review');

        $this->get(route('service-requests.index', ['status' => ServiceRequest::STATUS_COMPLETED]))
            ->assertOk()
            ->assertSee('View details')
            ->assertDontSee('Review</a>', false);
    }

    public function test_staff_and_residents_see_the_same_philippine_submission_and_review_times(): void
    {
        $this->travelTo(Carbon::parse('2026-10-03 20:00:00', 'UTC'));
        $staff = User::factory()->create();
        $resident = Resident::factory()->create();
        $residentUser = User::factory()->resident()->for($resident)->create();
        $serviceRequest = ServiceRequest::factory()->for($resident)->create([
            'status' => ServiceRequest::STATUS_COMPLETED,
            'created_at' => '2026-10-03 18:30:00',
            'reviewed_at' => '2026-10-03 19:00:00',
            'reviewed_by' => $staff->id,
            'response_note' => 'Please collect the document at the barangay hall.',
        ]);

        $this->actingAs($staff)->get(route('service-requests.show', $serviceRequest))
            ->assertOk()
            ->assertSee('Submitted Oct 4, 2026 at 2:30 AM')
            ->assertSee('Oct 4, 2026 at 3:00 AM');
        $this->get(route('service-requests.index', ['status' => ServiceRequest::STATUS_COMPLETED]))
            ->assertOk()
            ->assertSee('Oct 4, 2026');

        $this->actingAs($residentUser)->get(route('account.requests.show', $serviceRequest))
            ->assertOk()
            ->assertSee('Oct 4, 2026 at 2:30 AM')
            ->assertSee('Oct 4, 2026 at 3:00 AM');
    }

    public function test_staff_completes_a_document_request_once_and_creates_a_certificate(): void
    {
        $resident = Resident::factory()->create();
        $residentUser = User::factory()->resident()->create(['resident_id' => $resident->id]);
        $serviceRequest = ServiceRequest::factory()->for($resident)->create([
            'certificate_type' => 'Certificate of Indigency',
            'fee_amount' => 0,
        ]);
        $staff = User::factory()->create();
        $this->actingAs($staff);

        $this->get(route('service-requests.index'))->assertOk()
            ->assertSee($resident->full_name);
        $this->get(route('service-requests.show', $serviceRequest))->assertOk()
            ->assertSee('Approve request');
        $this->post(route('service-requests.review', $serviceRequest), [
            'decision' => 'complete',
            'response_note' => 'Please collect the document at the barangay hall.',
        ])->assertRedirect(route('service-requests.show', $serviceRequest));

        $serviceRequest->refresh();
        $this->assertSame(ServiceRequest::STATUS_COMPLETED, $serviceRequest->status);
        $this->assertSame($staff->id, $serviceRequest->reviewed_by);
        $this->assertNotNull($serviceRequest->reviewed_at);
        $this->assertSame(1, Certificate::query()->count());
        $this->assertSame($serviceRequest->certificate_id, Certificate::query()->firstOrFail()->id);
        $this->assertSame($resident->id, Certificate::query()->firstOrFail()->resident_id);
        $this->delete(route('certificates.destroy', $serviceRequest->certificate_id))
            ->assertSessionHas('warning');
        $this->assertSame(1, Certificate::query()->count());

        $this->post(route('service-requests.review', $serviceRequest), ['decision' => 'complete'])
            ->assertSessionHas('warning');
        $this->assertSame(1, Certificate::query()->count());

        $this->actingAs($residentUser)
            ->get(route('account.requests.show', $serviceRequest))
            ->assertOk()->assertSee('Please collect the document at the barangay hall.');
    }

    public function test_staff_records_a_blotter_only_after_review(): void
    {
        $resident = Resident::factory()->create(['first_name' => 'Maria', 'last_name' => 'Santos']);
        $staff = User::factory()->create();
        $serviceRequest = ServiceRequest::factory()->blotter()->for($resident)->create();
        $response = $this->actingAs($staff)
            ->post(route('service-requests.review', $serviceRequest), ['decision' => 'complete']);

        $blotter = Blotter::query()->firstOrFail();
        $response->assertRedirect(route('blotters.show', $blotter));
        $this->assertSame($resident->full_name, $blotter->complainant);
        $this->assertSame($serviceRequest->respondent, $blotter->respondent);
        $this->assertSame(Blotter::STATUS_ACCEPTED, $blotter->status);
        $this->assertSame($staff->id, $blotter->assigned_to);
        $this->assertNotNull($blotter->accepted_at);
        $this->assertSame($blotter->id, $serviceRequest->fresh()->blotter_id);
        $this->delete(route('blotters.destroy', $blotter))->assertSessionHas('warning');
        $this->assertSame(1, Blotter::query()->count());
    }

    public function test_declining_requires_a_reason_and_does_not_create_an_official_record(): void
    {
        $serviceRequest = ServiceRequest::factory()->create();
        $this->actingAs(User::factory()->create());

        $this->post(route('service-requests.review', $serviceRequest), ['decision' => 'decline'])
            ->assertSessionHasErrors('response_note');
        $this->withCookie(config('session.cookie'), session()->getId())
            ->get(route('service-requests.show', $serviceRequest))
            ->assertSee('aria-describedby="response_note_help response_note-error"', false)
            ->assertSee('id="response_note-error"', false);
        $this->post(route('service-requests.review', $serviceRequest), [
            'decision' => 'decline',
            'response_note' => 'Please provide a clearer purpose.',
        ])->assertRedirect(route('service-requests.show', $serviceRequest));

        $this->assertSame(ServiceRequest::STATUS_DECLINED, $serviceRequest->fresh()->status);
        $this->assertSame(0, Certificate::query()->count());
        $this->assertSame(0, Blotter::query()->count());
        $this->get(route('service-requests.index', ['status' => 'Declined']))->assertOk();
        $this->get(route('service-requests.show', $serviceRequest))
            ->assertOk()->assertSee('Please provide a clearer purpose.');
    }

    public function test_residents_cannot_access_staff_review_routes(): void
    {
        $resident = Resident::factory()->create();
        $serviceRequest = ServiceRequest::factory()->for($resident)->create();
        $this->actingAs(User::factory()->resident()->create(['resident_id' => $resident->id]));

        $this->get(route('service-requests.index'))->assertRedirect(route('account'));
        $this->get(route('service-requests.show', $serviceRequest))->assertRedirect(route('account'));
        $this->postJson(route('service-requests.review', $serviceRequest), ['decision' => 'complete'])
            ->assertForbidden();

        $this->assertSame(ServiceRequest::STATUS_PENDING, $serviceRequest->fresh()->status);
        $this->assertSame(0, Certificate::query()->count());
    }

    public function test_staff_review_shows_clear_automated_eligibility_checks_when_no_flags_exist(): void
    {
        $resident = Resident::factory()->create([
            'first_name' => 'Elena',
            'middle_name' => 'Reyes',
            'last_name' => 'Mendoza',
            'address' => 'Purok 2, Barangay Kay-Anlog',
            'is_voter' => true,
        ]);
        User::factory()->resident()->for($resident)->create();

        $serviceRequest = ServiceRequest::factory()->for($resident)->create([
            'certificate_type' => 'Barangay Clearance',
            'purpose' => 'Local employment requirement',
            'fee_amount' => 50,
            'status' => ServiceRequest::STATUS_PENDING,
        ]);

        $this->actingAs(User::factory()->create())
            ->get(route('service-requests.show', $serviceRequest))
            ->assertOk()
            ->assertSee('Automated eligibility checks')
            ->assertSee('All automated checks clear')
            ->assertSee('Verified profile')
            ->assertSee('No active cases')
            ->assertSee('No duplicates')
            ->assertSee('Payment-protected');
    }

    public function test_staff_review_flags_active_respondent_blotter_for_barangay_clearance(): void
    {
        $resident = Resident::factory()->create([
            'first_name' => 'Juan',
            'middle_name' => 'Santos',
            'last_name' => 'Dela Cruz',
            'address' => 'Purok 4, Barangay Kay-Anlog',
        ]);
        User::factory()->resident()->for($resident)->create();

        $blotter = Blotter::factory()->create([
            'complainant' => 'Pedro Bautista',
            'respondent' => 'Juan Dela Cruz',
            'status' => Blotter::STATUS_MEDIATION,
        ]);

        $serviceRequest = ServiceRequest::factory()->for($resident)->create([
            'certificate_type' => 'Barangay Clearance',
            'purpose' => 'Employment clearance',
            'fee_amount' => 50,
            'status' => ServiceRequest::STATUS_PENDING,
        ]);

        $this->actingAs(User::factory()->create())
            ->get(route('service-requests.show', $serviceRequest))
            ->assertOk()
            ->assertSee('Hold — 1 flagged record')
            ->assertSee('Derogatory record found')
            ->assertSee('Case #'.$blotter->id.' · Under Mediation')
            ->assertSee(route('blotters.show', $blotter), false)
            ->assertSee('Flagged record detected in automated eligibility checks.');
    }

    public function test_settled_respondent_blotter_does_not_flag_a_derogatory_hold(): void
    {
        $resident = Resident::factory()->create([
            'first_name' => 'Carlo',
            'middle_name' => null,
            'last_name' => 'Navarro',
            'address' => 'Purok 1, Barangay Kay-Anlog',
        ]);
        User::factory()->resident()->for($resident)->create();

        Blotter::factory()->create([
            'complainant' => 'Rosa Lim',
            'respondent' => 'Carlo Navarro',
            'status' => Blotter::STATUS_SETTLED,
        ]);

        $serviceRequest = ServiceRequest::factory()->for($resident)->create([
            'certificate_type' => 'Barangay Clearance',
            'purpose' => 'Bank account opening',
            'fee_amount' => 50,
            'status' => ServiceRequest::STATUS_PENDING,
        ]);

        $this->actingAs(User::factory()->create())
            ->get(route('service-requests.show', $serviceRequest))
            ->assertOk()
            ->assertSee('All automated checks clear')
            ->assertSee('Past case closed')
            ->assertDontSee('Derogatory record found');
    }

    public function test_staff_review_flags_duplicate_open_requests_and_frequent_indigency_requests(): void
    {
        $resident = Resident::factory()->create([
            'first_name' => 'Liza',
            'last_name' => 'Villanueva',
            'address' => 'Purok 3, Barangay Kay-Anlog',
        ]);
        User::factory()->resident()->for($resident)->create();

        $duplicate = ServiceRequest::factory()->for($resident)->create([
            'certificate_type' => 'Certificate of Indigency',
            'purpose' => 'Medical assistance',
            'fee_amount' => 0,
            'status' => ServiceRequest::STATUS_PENDING,
        ]);

        Certificate::factory()->count(2)->create([
            'resident_id' => $resident->id,
            'certificate_type' => 'Certificate of Indigency',
            'date_issued' => today('Asia/Manila')->subDays(10),
        ]);

        $serviceRequest = ServiceRequest::factory()->for($resident)->create([
            'certificate_type' => 'Certificate of Indigency',
            'purpose' => 'Scholarship application',
            'fee_amount' => 0,
            'status' => ServiceRequest::STATUS_PENDING,
        ]);

        $this->actingAs(User::factory()->create())
            ->get(route('service-requests.show', $serviceRequest))
            ->assertOk()
            ->assertSee('2 items need attention')
            ->assertSee('Duplicate open request')
            ->assertSee($duplicate->referenceCode())
            ->assertSee('Frequent free requests')
            ->assertSee('One or more items need attention in the automated eligibility checks.');
    }

    public function test_approving_a_paid_certificate_emails_the_resident_to_proceed_to_payment(): void
    {
        Mail::fake();

        $resident = Resident::factory()->create([
            'first_name' => 'Kiervin',
            'last_name' => 'Dixon',
        ]);
        $residentUser = User::factory()->resident()->for($resident)->create([
            'email' => 'kiervin.resident@example.test',
        ]);
        $serviceRequest = ServiceRequest::factory()->for($resident)->create([
            'certificate_type' => 'Barangay Clearance',
            'purpose' => 'Local employment',
            'fee_amount' => 50,
            'status' => ServiceRequest::STATUS_PENDING,
        ]);

        $this->actingAs(User::factory()->create())
            ->post(route('service-requests.review', $serviceRequest), [
                'decision' => 'complete',
                'response_note' => 'Verified. Please settle via PayPal or at Window 2.',
            ])
            ->assertRedirect(route('service-requests.show', $serviceRequest));

        Mail::assertSent(ServiceRequestReviewedMail::class, 1);
        Mail::assertSent(ServiceRequestReviewedMail::class, function (ServiceRequestReviewedMail $mail) use ($residentUser, $serviceRequest): bool {
            return $mail->hasTo($residentUser->email)
                && $mail->outcome === 'awaiting-payment'
                && $mail->referenceNumber === $serviceRequest->referenceCode()
                && $mail->documentTitle === 'Barangay Clearance'
                && $mail->feeLabel === '₱50.00'
                && $mail->responseNote === 'Verified. Please settle via PayPal or at Window 2.'
                && $mail->actionUrl === route('account.requests.show', $serviceRequest);
        });
    }

    public function test_declining_a_request_emails_the_resident_with_the_decline_reason(): void
    {
        Mail::fake();

        $resident = Resident::factory()->create([
            'first_name' => 'Maria',
            'last_name' => 'Santos',
        ]);
        $residentUser = User::factory()->resident()->for($resident)->create([
            'email' => 'maria.resident@example.test',
        ]);
        $serviceRequest = ServiceRequest::factory()->for($resident)->create([
            'certificate_type' => 'Barangay Clearance',
            'purpose' => 'Employment',
            'fee_amount' => 50,
            'status' => ServiceRequest::STATUS_PENDING,
        ]);

        $this->actingAs(User::factory()->create())
            ->post(route('service-requests.review', $serviceRequest), [
                'decision' => 'decline',
                'response_note' => 'Pending Lupon mediation case must be settled first.',
            ])
            ->assertRedirect(route('service-requests.show', $serviceRequest));

        Mail::assertSent(ServiceRequestReviewedMail::class, 1);
        Mail::assertSent(ServiceRequestReviewedMail::class, function (ServiceRequestReviewedMail $mail) use ($residentUser, $serviceRequest): bool {
            return $mail->hasTo($residentUser->email)
                && $mail->outcome === 'declined'
                && $mail->referenceNumber === $serviceRequest->referenceCode()
                && $mail->responseNote === 'Pending Lupon mediation case must be settled first.';
        });
    }

    public function test_approving_a_free_certificate_emails_the_resident_with_pickup_and_control_number(): void
    {
        Mail::fake();

        $resident = Resident::factory()->create();
        $residentUser = User::factory()->resident()->for($resident)->create([
            'email' => 'indigency.resident@example.test',
        ]);
        $serviceRequest = ServiceRequest::factory()->for($resident)->create([
            'certificate_type' => 'Certificate of Indigency',
            'purpose' => 'Medical assistance',
            'fee_amount' => 0,
            'status' => ServiceRequest::STATUS_PENDING,
        ]);

        $this->actingAs(User::factory()->create())
            ->post(route('service-requests.review', $serviceRequest), [
                'decision' => 'complete',
            ])
            ->assertRedirect(route('service-requests.show', $serviceRequest));

        $serviceRequest->refresh();

        Mail::assertSent(ServiceRequestReviewedMail::class, 1);
        Mail::assertSent(ServiceRequestReviewedMail::class, function (ServiceRequestReviewedMail $mail) use ($residentUser, $serviceRequest): bool {
            return $mail->hasTo($residentUser->email)
                && $mail->outcome === 'completed'
                && $mail->feeLabel === 'Free'
                && $mail->certificateControlNumber === $serviceRequest->certificate?->controlNumber();
        });
    }
}
