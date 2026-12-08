<?php

namespace Database\Seeders;

use App\Models\Resident;
use App\Models\Sector;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;

class SectorSeeder extends Seeder
{
    /**
     * Standard Barangay Kay-Anlog RBIM demographic sectors.
     *
     * @var list<array{name: string, slug: string, description: string}>
     */
    public const DEFAULT_SECTORS = [
        [
            'name' => 'Senior Citizen',
            'slug' => 'senior-citizen',
            'description' => 'Residents aged 60 years and older eligible for OSCA and senior assistance programs.',
        ],
        [
            'name' => 'Person with Disability (PWD)',
            'slug' => 'pwd',
            'description' => 'Residents registered under the barangay Persons with Disability registry.',
        ],
        [
            'name' => 'Solo Parent',
            'slug' => 'solo-parent',
            'description' => 'Single parents raising dependents under RA 8972 / RA 11861 welfare support.',
        ],
        [
            'name' => '4Ps Beneficiary',
            'slug' => '4ps-beneficiary',
            'description' => 'Household members enrolled in the DSWD Pantawid Pamilyang Pilipino Program.',
        ],
        [
            'name' => 'Youth / SK Member',
            'slug' => 'youth-sk',
            'description' => 'Katipunan ng Kabataan members aged 15 to 30 participating in Sangguniang Kabataan programs.',
        ],
        [
            'name' => 'Indigent Household',
            'slug' => 'indigent-household',
            'description' => 'Verified low-income residents eligible for free Certificates of Indigency and social aid.',
        ],
    ];

    public function run(): void
    {
        $sectorsBySlug = [];
        foreach (self::DEFAULT_SECTORS as $sectorData) {
            $sectorsBySlug[$sectorData['slug']] = Sector::query()->updateOrCreate(
                ['slug' => $sectorData['slug']],
                [
                    'name' => $sectorData['name'],
                    'description' => $sectorData['description'],
                ],
            );
        }

        if (DB::table('resident_sector')->exists()) {
            return;
        }

        $now = now();
        Resident::query()->orderBy('id')->each(function (Resident $resident) use ($sectorsBySlug, $now): void {
            $attach = [];

            if ($resident->birthdate !== null) {
                $age = $resident->birthdate->age;

                if ($age >= 60 && isset($sectorsBySlug['senior-citizen'])) {
                    $attach[$sectorsBySlug['senior-citizen']->id] = ['assigned_at' => $now];
                } elseif ($age >= 15 && $age <= 30 && isset($sectorsBySlug['youth-sk'])) {
                    $attach[$sectorsBySlug['youth-sk']->id] = ['assigned_at' => $now];
                }
            }

            if ($attach !== []) {
                $resident->sectors()->syncWithoutDetaching($attach);
            }
        });
    }
}
