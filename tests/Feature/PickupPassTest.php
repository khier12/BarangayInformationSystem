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
}
