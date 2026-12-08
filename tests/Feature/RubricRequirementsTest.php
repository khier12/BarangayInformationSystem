<?php

namespace Tests\Feature;

use App\Models\IncidentReport;
use App\Models\Resident;
use App\Models\Sector;
use App\Models\ServiceRequest;
use App\Models\User;
use Database\Seeders\SectorSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Gate;
use Tests\TestCase;

class RubricRequirementsTest extends TestCase
{
    use RefreshDatabase;

    public function test_sector_seeder_populates_rbim_sectors_and_supports_many_to_many_resident_crud(): void
    {
        $this->seed(SectorSeeder::class);

        $this->assertDatabaseCount('sectors', 6);
        $senior = Sector::where('slug', 'senior-citizen')->firstOrFail();
        $pwd = Sector::where('slug', 'pwd')->firstOrFail();

        $staff = User::factory()->create(['role' => 'staff']);

        $storeResponse = $this->actingAs($staff)->post(route('residents.store'), [
            'first_name' => 'Elena',
            'middle_name' => 'Cruz',
            'last_name' => 'Mendoza',
            'birthdate' => '1958-04-12',
            'gender' => 'Female',
            'civil_status' => 'Widowed',
            'address' => 'Purok 2, Barangay Kay-Anlog',
            'contact_number' => '09171234567',
            'is_voter' => '1',
            'sector_ids' => [$senior->id, $pwd->id],
        ]);

        $storeResponse->assertRedirect(route('residents.index'));

        $resident = Resident::where('first_name', 'Elena')->where('last_name', 'Mendoza')->firstOrFail();
        $this->assertEqualsCanonicalizing(
            [$senior->id, $pwd->id],
            $resident->sectors()->pluck('sectors.id')->all(),
        );
        $this->assertTrue(Resident::inSector('senior-citizen')->whereKey($resident->id)->exists());
        $this->assertTrue(Resident::registeredVoters()->whereKey($resident->id)->exists());
        $this->assertTrue($senior->residents()->whereKey($resident->id)->exists());

        $this->actingAs($staff)
            ->get(route('residents.index', ['sector' => 'senior-citizen']))
            ->assertOk()
            ->assertSee('Elena Cruz Mendoza')
            ->assertSee('Senior Citizen');

        $updateResponse = $this->actingAs($staff)->put(route('residents.update', $resident), [
            '_sync_sectors' => '1',
            'first_name' => 'Elena',
            'middle_name' => 'Cruz',
            'last_name' => 'Mendoza',
            'birthdate' => '1958-04-12',
            'gender' => 'Female',
            'civil_status' => 'Widowed',
            'address' => 'Purok 2, Barangay Kay-Anlog',
            'contact_number' => '09171234567',
            'is_voter' => '1',
            'sector_ids' => [$pwd->id],
        ]);

        $updateResponse->assertRedirect(route('residents.index'));
        $this->assertSame([$pwd->id], $resident->fresh()->sectors()->pluck('sectors.id')->all());
    }

    public function test_policies_and_gates_enforce_role_and_assignment_authorization(): void
    {
        $staffOne = User::factory()->create(['role' => 'staff']);
        $staffTwo = User::factory()->create(['role' => 'staff']);
        $residentRecord = Resident::factory()->create();
        $otherResidentRecord = Resident::factory()->create();
        $residentUser = User::factory()->create([
            'role' => 'resident',
            'resident_id' => $residentRecord->id,
        ]);

        $this->assertTrue(Gate::forUser($staffOne)->allows('access-staff-workspace'));
        $this->assertTrue(Gate::forUser($staffOne)->allows('manage-barangay-records'));
        $this->assertFalse(Gate::forUser($residentUser)->allows('access-staff-workspace'));
        $this->assertTrue(Gate::forUser($residentUser)->allows('access-resident-portal'));

        $this->assertTrue(Gate::forUser($staffOne)->allows('create', Resident::class));
        $this->assertFalse(Gate::forUser($residentUser)->allows('create', Resident::class));
        $this->assertTrue(Gate::forUser($residentUser)->allows('view', $residentRecord));
        $this->assertFalse(Gate::forUser($residentUser)->allows('view', $otherResidentRecord));

        $serviceRequest = ServiceRequest::factory()->create([
            'resident_id' => $residentRecord->id,
        ]);
        $this->assertTrue(Gate::forUser($staffOne)->allows('review', $serviceRequest));
        $this->assertFalse(Gate::forUser($residentUser)->allows('review', $serviceRequest));
        $this->assertTrue(Gate::forUser($residentUser)->allows('view', $serviceRequest));

        $incidentReport = IncidentReport::factory()->create([
            'resident_id' => $residentRecord->id,
            'status' => IncidentReport::STATUS_ASSIGNED,
            'assigned_to' => $staffOne->id,
            'assigned_team' => 'tanod',
            'keep_identity_confidential' => true,
        ]);

        $this->assertTrue(Gate::forUser($staffOne)->allows('update', $incidentReport));
        $this->assertTrue(Gate::forUser($staffOne)->allows('viewIdentity', $incidentReport));
        $this->assertFalse(Gate::forUser($staffTwo)->allows('update', $incidentReport));
        $this->assertFalse(Gate::forUser($staffTwo)->allows('viewIdentity', $incidentReport));

        // Second staff member attempting to update an incident assigned to Staff One receives 403 Forbidden
        $this->actingAs($staffTwo)
            ->post(route('incident-reports.update', $incidentReport), [
                'action' => 'advance',
                'message' => 'Unauthorized takeover attempt',
            ])
            ->assertForbidden();
    }

    public function test_daily_barangay_summary_artisan_command_outputs_metrics_and_validates_date(): void
    {
        $this->seed(SectorSeeder::class);
        $resident = Resident::factory()->create();
        $sector = Sector::where('slug', 'youth-sk')->firstOrFail();
        $resident->sectors()->attach($sector->id, ['assigned_at' => now()]);

        $this->artisan('barangay:daily-summary')
            ->expectsOutputToContain('Barangay Kay-Anlog — Daily Operational Summary')
            ->expectsOutputToContain('Registered Residents')
            ->expectsOutputToContain('Youth / SK Member')
            ->assertExitCode(0);

        $this->artisan('barangay:daily-summary', ['--date' => 'not-a-date'])
            ->expectsOutputToContain('Invalid --date format')
            ->assertExitCode(1);
    }
}
