<?php

namespace Tests\Feature;

use App\Models\Certificate;
use App\Models\Payment;
use App\Models\Resident;
use App\Models\ServiceRequest;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class PickupPassTest extends TestCase
{
    use RefreshDatabase;

    public function test_staff_can_search_certificates_by_request_ref_control_number_receipt_and_qr_payload(): void
    {
        $staff = User::factory()->create(['role' => 'staff']);
        $resident = Resident::factory()->create(['first_name' => 'Kiervin', 'last_name' => 'Dixon']);

        $olderCert = Certificate::factory()->for($resident)->create([
            'certificate_type' => 'Barangay Clearance',
            'purpose' => 'Old Purpose',
            'date_issued' => today(),
        ]);
        $targetCert = Certificate::factory()->for($resident)->create([
            'certificate_type' => 'Barangay Clearance',
            'purpose' => 'Local Employment Requirement',
            'date_issued' => today(),
        ]);
        $serviceRequest = ServiceRequest::factory()->for($resident)->create([
            'type' => ServiceRequest::TYPE_CERTIFICATE,
            'certificate_type' => 'Barangay Clearance',
            'purpose' => 'Local Employment Requirement',
            'fee_amount' => 50,
            'status' => ServiceRequest::STATUS_COMPLETED,
            'certificate_id' => $targetCert->id,
        ]);
        Payment::factory()->paypal()->paid()->for($serviceRequest)->create([
            'receipt_number' => '6KY472636Y4642201',
        ]);

        // Newest certificate appears first on same issuance date
        $indexResponse = $this->actingAs($staff)->get(route('certificates.index'))->assertOk();
        $this->assertSame(
            [$targetCert->id, $olderCert->id],
            $indexResponse->viewData('certificates')->getCollection()->modelKeys(),
        );
        $indexResponse->assertSee($serviceRequest->referenceCode());
        $indexResponse->assertSee('6KY472636Y4642201');

        // Search by REQ-YYYY-XXXX
        $this->actingAs($staff)
            ->get(route('certificates.index', ['search' => $serviceRequest->referenceCode()]))
            ->assertOk()
            ->assertSee('#'.$targetCert->controlNumber())
            ->assertDontSee('#'.$olderCert->controlNumber());

        // Search by #CERT-XXXX
        $this->actingAs($staff)
            ->get(route('certificates.index', ['search' => '#'.$targetCert->controlNumber()]))
            ->assertOk()
            ->assertSee('#'.$targetCert->controlNumber())
            ->assertDontSee('#'.$olderCert->controlNumber());

        // Search by PayPal / OR Receipt #
        $this->actingAs($staff)
            ->get(route('certificates.index', ['search' => '6KY472636Y4642201']))
            ->assertOk()
            ->assertSee('#'.$targetCert->controlNumber())
            ->assertDontSee('#'.$olderCert->controlNumber());

        // Search by full scanned QR payload
        $qrPayload = "KAY-ANLOG-CONNECT|{$serviceRequest->referenceCode()}|REQ_ID:{$serviceRequest->id}|STATUS:Completed";
        $this->actingAs($staff)
            ->get(route('certificates.index', ['search' => $qrPayload]))
            ->assertOk()
            ->assertSee('#'.$targetCert->controlNumber())
            ->assertDontSee('#'.$olderCert->controlNumber());

        // Staff service requests page also finds it across statuses
        $this->actingAs($staff)
            ->get(route('service-requests.index', ['search' => $serviceRequest->referenceCode()]))
            ->assertOk()
            ->assertSee($serviceRequest->referenceCode())
            ->assertSee('#'.$targetCert->controlNumber());
    }

    public function test_staff_pickup_pass_lookup_verifies_qr_request_certificate_and_receipt(): void
    {
        $staff = User::factory()->create(['role' => 'staff']);
        $resident = Resident::factory()->create(['first_name' => 'Kiervin', 'last_name' => 'Dixon']);
        $residentUser = User::factory()->create(['role' => 'resident', 'resident_id' => $resident->id]);

        $cert = Certificate::factory()->for($resident)->create([
            'certificate_type' => 'Barangay Clearance',
            'purpose' => 'Local Employment Requirement',
            'fee' => 50,
        ]);
        $serviceRequest = ServiceRequest::factory()->for($resident)->create([
            'type' => ServiceRequest::TYPE_CERTIFICATE,
            'certificate_type' => 'Barangay Clearance',
            'purpose' => 'Local Employment Requirement',
            'fee_amount' => 50,
            'status' => ServiceRequest::STATUS_COMPLETED,
            'certificate_id' => $cert->id,
        ]);
        Payment::factory()->paypal()->paid()->for($serviceRequest)->create([
            'receipt_number' => '6KY472636Y4642201',
        ]);

        // Resident cannot use staff lookup endpoint
        $this->actingAs($residentUser)
            ->getJson(route('pickup-pass.lookup', ['code' => $serviceRequest->referenceCode()]))
            ->assertForbidden();

        // Lookup by scanned QR payload returns verified certificate & print URL
        $qr = "KAY-ANLOG-CONNECT|{$serviceRequest->referenceCode()}|REQ_ID:{$serviceRequest->id}|STATUS:Completed";
        $this->actingAs($staff)
            ->getJson(route('pickup-pass.lookup', ['code' => $qr]))
            ->assertOk()
            ->assertJsonPath('found', true)
            ->assertJsonPath('request_reference', $serviceRequest->referenceCode())
            ->assertJsonPath('certificate_control', '#'.$cert->controlNumber())
            ->assertJsonPath('receipt_number', '6KY472636Y4642201')
            ->assertJsonPath('certificate_url', route('certificates.show', $cert));

        // Lookup by receipt number
        $this->actingAs($staff)
            ->getJson(route('pickup-pass.lookup', ['code' => '6KY472636Y4642201']))
            ->assertOk()
            ->assertJsonPath('found', true)
            ->assertJsonPath('certificate_control', '#'.$cert->controlNumber());

        // Lookup walk-in certificate (no service request)
        $walkIn = Certificate::factory()->for($resident)->create([
            'certificate_type' => 'Certificate of Indigency',
            'fee' => 0,
        ]);
        $this->actingAs($staff)
            ->getJson(route('pickup-pass.lookup', ['code' => '#'.$walkIn->controlNumber()]))
            ->assertOk()
            ->assertJsonPath('found', true)
            ->assertJsonPath('kind', 'certificate')
            ->assertJsonPath('certificate_url', route('certificates.show', $walkIn));

        // Unknown code returns found: false cleanly
        $this->actingAs($staff)
            ->getJson(route('pickup-pass.lookup', ['code' => 'REQ-2026-9999']))
            ->assertOk()
            ->assertJsonPath('found', false);
    }

    public function test_certificate_print_and_release_tracking_prevents_duplicate_claims(): void
    {
        $staff = User::factory()->create(['role' => 'staff', 'name' => 'Barangay Admin']);
        $resident = Resident::factory()->create(['first_name' => 'Kiervin', 'last_name' => 'Dixon']);
        $residentUser = User::factory()->create(['role' => 'resident', 'resident_id' => $resident->id]);

        $cert = Certificate::factory()->for($resident)->create([
            'certificate_type' => 'Barangay Clearance',
            'purpose' => 'Local Employment Requirement',
            'fee' => 50,
        ]);
        $serviceRequest = ServiceRequest::factory()->for($resident)->create([
            'type' => ServiceRequest::TYPE_CERTIFICATE,
            'certificate_type' => 'Barangay Clearance',
            'purpose' => 'Local Employment Requirement',
            'fee_amount' => 50,
            'status' => ServiceRequest::STATUS_COMPLETED,
            'certificate_id' => $cert->id,
        ]);

        // 1. Staff prints the certificate -> print_count increments
        $this->actingAs($staff)
            ->postJson(route('certificates.print', $cert))
            ->assertOk()
            ->assertJsonPath('print_count', 1);

        $this->assertSame(1, $cert->fresh()->print_count);
        $this->assertNotNull($cert->fresh()->last_printed_at);

        // 2. Pickup pass lookup before release shows ready & not yet released
        $this->actingAs($staff)
            ->getJson(route('pickup-pass.lookup', ['code' => $serviceRequest->referenceCode()]))
            ->assertOk()
            ->assertJsonPath('is_released', false)
            ->assertJsonPath('print_count', 1)
            ->assertJsonPath('release_url', route('certificates.release', $cert));

        // 3. Staff marks certificate as released (first time succeeds)
        $this->actingAs($staff)
            ->postJson(route('certificates.release', $cert), ['claimed_by' => 'Kiervin Dixon'])
            ->assertOk()
            ->assertJsonPath('released', true)
            ->assertJsonPath('already_released', false)
            ->assertJsonPath('claimed_by', 'Kiervin Dixon')
            ->assertJsonPath('released_by', 'Barangay Admin');

        $cert->refresh();
        $this->assertTrue($cert->isReleased());
        $this->assertSame($staff->id, $cert->released_by);
        $this->assertSame('Kiervin Dixon', $cert->claimed_by);

        // 4. Attempting a second release returns 409 Conflict (anti-duplicate claim)
        $this->actingAs($staff)
            ->postJson(route('certificates.release', $cert), ['claimed_by' => 'Someone Else'])
            ->assertStatus(409)
            ->assertJsonPath('released', false)
            ->assertJsonPath('already_released', true)
            ->assertJsonPath('claimed_by', 'Kiervin Dixon');

        // 5. Pickup pass lookup now flags is_released = true and clears release_url
        $this->actingAs($staff)
            ->getJson(route('pickup-pass.lookup', ['code' => $serviceRequest->referenceCode()]))
            ->assertOk()
            ->assertJsonPath('is_released', true)
            ->assertJsonPath('claimed_by', 'Kiervin Dixon')
            ->assertJsonPath('released_by', 'Barangay Admin')
            ->assertJsonPath('release_url', null);

        // 6. Certificate show & index render released status, and resident view reflects claim
        $this->actingAs($staff)
            ->get(route('certificates.show', $cert))
            ->assertOk()
            ->assertSee('Already Released / Claimed')
            ->assertSee('Printed 1×');

        $this->actingAs($staff)
            ->get(route('certificates.index'))
            ->assertOk()
            ->assertSee('Released');

        $this->actingAs($residentUser)
            ->get(route('account.requests.show', $serviceRequest))
            ->assertOk()
            ->assertSee('Your document has been claimed');

        // 7. Residents cannot trigger staff print or release endpoints
        $this->actingAs($residentUser)
            ->postJson(route('certificates.release', $cert))
            ->assertForbidden();
        $this->actingAs($residentUser)
            ->postJson(route('certificates.print', $cert))
            ->assertForbidden();
    }
}
