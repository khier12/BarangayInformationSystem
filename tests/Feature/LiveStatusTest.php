<?php

namespace Tests\Feature;

use App\Models\Blotter;
use App\Models\Certificate;
use App\Models\IncidentReport;
use App\Models\Resident;
use App\Models\ServiceRequest;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class LiveStatusTest extends TestCase
{
    use RefreshDatabase;

    public function test_staff_live_status_detects_new_requests_incidents_blotters_and_certificates(): void
    {
        $staff = User::factory()->create(['role' => 'staff']);
        $resident = Resident::factory()->create();

        $dashBefore = $this->actingAs($staff)
            ->getJson(route('staff.live-status', ['scope' => 'dashboard']))
            ->assertOk()
            ->json('signature');

        $reqListBefore = $this->actingAs($staff)
            ->getJson(route('staff.live-status', ['scope' => 'service-requests']))
            ->assertOk()
            ->json('signature');

        // Brand-new resident request changes both dashboard and service-requests signatures
        $serviceRequest = ServiceRequest::factory()->create([
            'resident_id' => $resident->id,
            'status' => ServiceRequest::STATUS_PENDING,
        ]);

        $dashAfterReq = $this->actingAs($staff)
            ->getJson(route('staff.live-status', ['scope' => 'dashboard']))
            ->assertOk()
            ->json('signature');
        $reqListAfter = $this->actingAs($staff)
            ->getJson(route('staff.live-status', ['scope' => 'service-requests']))
            ->assertOk()
            ->json('signature');

        $this->assertNotSame($dashBefore, $dashAfterReq);
        $this->assertNotSame($reqListBefore, $reqListAfter);

        // Staff incident reports list & detail detect new report and status progression
        $incListBefore = $this->actingAs($staff)
            ->getJson(route('staff.live-status', ['scope' => 'incident-reports']))
            ->assertOk()
            ->json('signature');

        $report = IncidentReport::factory()->create([
            'resident_id' => $resident->id,
            'status' => IncidentReport::STATUS_SUBMITTED,
        ]);

        $incListAfter = $this->actingAs($staff)
            ->getJson(route('staff.live-status', ['scope' => 'incident-reports']))
            ->assertOk()
            ->json('signature');
        $this->assertNotSame($incListBefore, $incListAfter);

        $incDetailBefore = $this->actingAs($staff)
            ->getJson(route('staff.live-status', ['scope' => 'incident-report', 'id' => $report->id]))
            ->assertOk()
            ->assertJsonPath('done', false)
            ->json('signature');

        $report->update(['status' => IncidentReport::STATUS_CLOSED]);

        $incDetailAfter = $this->actingAs($staff)
            ->getJson(route('staff.live-status', ['scope' => 'incident-report', 'id' => $report->id]))
            ->assertOk()
            ->assertJsonPath('done', true)
            ->json('signature');
        $this->assertNotSame($incDetailBefore, $incDetailAfter);

        // Blotters list & detail detect new blotter and settlement
        $blottersBefore = $this->actingAs($staff)
            ->getJson(route('staff.live-status', ['scope' => 'blotters']))
            ->assertOk()
            ->json('signature');

        $blotter = Blotter::factory()->create(['status' => Blotter::STATUS_PENDING]);
        $blottersAfter = $this->actingAs($staff)
            ->getJson(route('staff.live-status', ['scope' => 'blotters']))
            ->assertOk()
            ->json('signature');
        $this->assertNotSame($blottersBefore, $blottersAfter);

        $blotterDetailBefore = $this->actingAs($staff)
            ->getJson(route('staff.live-status', ['scope' => 'blotter', 'id' => $blotter->id]))
            ->assertOk()
            ->assertJsonPath('done', false)
            ->json('signature');

        $blotter->update(['status' => Blotter::STATUS_SETTLED]);
        $blotterDetailAfter = $this->actingAs($staff)
            ->getJson(route('staff.live-status', ['scope' => 'blotter', 'id' => $blotter->id]))
            ->assertOk()
            ->assertJsonPath('done', true)
            ->json('signature');
        $this->assertNotSame($blotterDetailBefore, $blotterDetailAfter);

        // Certificates list detects newly issued certificate
        $certsBefore = $this->actingAs($staff)
            ->getJson(route('staff.live-status', ['scope' => 'certificates']))
            ->assertOk()
            ->json('signature');

        Certificate::factory()->create(['resident_id' => $resident->id]);
        $certsAfter = $this->actingAs($staff)
            ->getJson(route('staff.live-status', ['scope' => 'certificates']))
            ->assertOk()
            ->json('signature');
        $this->assertNotSame($certsBefore, $certsAfter);

        // Staff pages render live-refresh hooks cleanly
        $this->actingAs($staff)->get(route('dashboard'))->assertOk()->assertSee('data-live-target="staff-dashboard"', false);
        $this->actingAs($staff)->get(route('service-requests.index'))->assertOk()->assertSee('data-live-target="staff-requests-list"', false);
        $this->actingAs($staff)->get(route('service-requests.show', $serviceRequest))->assertOk()->assertSee('data-live-target="staff-request-detail"', false);
        $this->actingAs($staff)->get(route('incident-reports.index'))->assertOk()->assertSee('data-live-target="staff-incident-reports"', false);
        $this->actingAs($staff)->get(route('blotters.index'))->assertOk()->assertSee('data-live-target="staff-blotters"', false);
        $this->actingAs($staff)->get(route('certificates.index'))->assertOk()->assertSee('data-live-target="staff-certificates"', false);
    }

    public function test_resident_live_status_tracks_request_blotter_and_incident_changes_with_isolation(): void
    {
        $residentOne = Resident::factory()->create();
        $userOne = User::factory()->create(['role' => 'resident', 'resident_id' => $residentOne->id]);
        $residentTwo = Resident::factory()->create();
        $userTwo = User::factory()->create(['role' => 'resident', 'resident_id' => $residentTwo->id]);

        // Residents cannot hit the staff live-status endpoint
        $this->actingAs($userOne)
            ->getJson(route('staff.live-status', ['scope' => 'dashboard']))
            ->assertForbidden();

        $dashBefore = $this->actingAs($userOne)
            ->getJson(route('account.live-status', ['scope' => 'dashboard']))
            ->assertOk()
            ->json('signature');

        $blotter = Blotter::factory()->create(['status' => Blotter::STATUS_PENDING]);
        $blotterReq = ServiceRequest::factory()->create([
            'resident_id' => $residentOne->id,
            'type' => ServiceRequest::TYPE_BLOTTER,
            'status' => ServiceRequest::STATUS_COMPLETED,
            'blotter_id' => $blotter->id,
        ]);

        // Completed blotter request stays active until blotter is Settled or Dismissed
        $reqBefore = $this->actingAs($userOne)
            ->getJson(route('account.live-status', ['scope' => 'request', 'id' => $blotterReq->id]))
            ->assertOk()
            ->assertJsonPath('done', false)
            ->json('signature');

        $blotter->update(['status' => Blotter::STATUS_SETTLED]);

        $reqAfter = $this->actingAs($userOne)
            ->getJson(route('account.live-status', ['scope' => 'request', 'id' => $blotterReq->id]))
            ->assertOk()
            ->assertJsonPath('done', true)
            ->json('signature');
        $this->assertNotSame($reqBefore, $reqAfter);

        // Incident status update flips resident dashboard, incidents list, and incident detail
        $report = IncidentReport::factory()->create([
            'resident_id' => $residentOne->id,
            'status' => IncidentReport::STATUS_SUBMITTED,
        ]);

        $incBefore = $this->actingAs($userOne)
            ->getJson(route('account.live-status', ['scope' => 'incident', 'id' => $report->id]))
            ->assertOk()
            ->assertJsonPath('done', false)
            ->json('signature');

        $report->update(['status' => IncidentReport::STATUS_RESPONDING]);
        $report->updates()->create([
            'status' => IncidentReport::STATUS_RESPONDING,
            'message' => 'Tanod team dispatched.',
        ]);

        $incAfter = $this->actingAs($userOne)
            ->getJson(route('account.live-status', ['scope' => 'incident', 'id' => $report->id]))
            ->assertOk()
            ->assertJsonPath('done', false)
            ->json('signature');
        $this->assertNotSame($incBefore, $incAfter);

        $dashAfter = $this->actingAs($userOne)
            ->getJson(route('account.live-status', ['scope' => 'dashboard']))
            ->assertOk()
            ->json('signature');
        $this->assertNotSame($dashBefore, $dashAfter);

        // Cross-resident isolation
        $this->actingAs($userTwo)
            ->getJson(route('account.live-status', ['scope' => 'request', 'id' => $blotterReq->id]))
            ->assertNotFound();
        $this->actingAs($userTwo)
            ->getJson(route('account.live-status', ['scope' => 'incident', 'id' => $report->id]))
            ->assertNotFound();

        // Resident pages render live-refresh hooks cleanly
        $this->actingAs($userOne)->get(route('account'))->assertOk()->assertSee('data-live-target="resident-dashboard"', false);
        $this->actingAs($userOne)->get(route('account.requests.index'))->assertOk()->assertSee('data-live-target="resident-requests-list"', false);
        $this->actingAs($userOne)->get(route('account.incidents.index'))->assertOk()->assertSee('data-live-target="resident-incidents-list"', false);
        $this->actingAs($userOne)->get(route('account.incidents.show', $report))->assertOk()->assertSee('data-live-target="resident-incident-detail"', false);
    }
}
