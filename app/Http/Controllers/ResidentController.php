<?php

namespace App\Http\Controllers;

use App\Http\RegistrationCodeSms;
use App\Http\Requests\SaveResidentRequest;
use App\Models\Household;
use App\Models\Resident;
use App\Models\Sector;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\View\View;

class ResidentController extends Controller
{
    /**
     * Display a listing of residents.
     */
    public function index(Request $request): View
    {
        Gate::authorize('viewAny', Resident::class);

        $filters = $request->validate([
            'search' => 'nullable|string|max:255',
            'gender' => 'nullable|in:Male,Female',
            'is_voter' => 'nullable|in:0,1',
            'sector' => 'nullable|string|exists:sectors,slug',
        ]);

        $query = Resident::with(['household', 'sectors']);

        if ($request->filled('search')) {
            $terms = preg_split('/\s+/', trim($filters['search']));

            foreach ($terms as $term) {
                $query->where(function (Builder $residentQuery) use ($term): void {
                    $residentQuery->where('first_name', 'like', "%{$term}%")
                        ->orWhere('middle_name', 'like', "%{$term}%")
                        ->orWhere('last_name', 'like', "%{$term}%")
                        ->orWhere('address', 'like', "%{$term}%")
                        ->orWhere('contact_number', 'like', "%{$term}%");
                });
            }
        }

        if (! empty($filters['gender'])) {
            $query->where('gender', $filters['gender']);
        }

        if (isset($filters['is_voter'])) {
            $query->where('is_voter', $filters['is_voter'] === '1');
        }

        if (! empty($filters['sector'])) {
            $query->inSector($filters['sector']);
        }

        $residents = $query->latest()->paginate(10)->withQueryString();
        $households = Household::orderBy('household_number')->get();
        $sectors = Sector::orderBy('name')->get();

        return view('residents.index', compact('residents', 'households', 'sectors'));
    }

    /**
     * Show the form for creating a new resident.
     */
    public function create(): View
    {
        Gate::authorize('create', Resident::class);

        $households = Household::orderBy('household_number')->get();
        $sectors = Sector::orderBy('name')->get();

        return view('residents.create', compact('households', 'sectors'));
    }

    /**
     * Store a newly created resident in storage.
     */
    public function store(SaveResidentRequest $request): RedirectResponse
    {
        Gate::authorize('create', Resident::class);

        $validated = $request->validated();
        $sectorIds = $validated['sector_ids'] ?? [];
        unset($validated['sector_ids']);

        $validated['is_voter'] = $request->boolean('is_voter');

        $resident = Resident::create($validated);

        if ($sectorIds !== []) {
            $resident->sectors()->sync(
                collect($sectorIds)->mapWithKeys(fn (int|string $id): array => [(int) $id => ['assigned_at' => now()]])->all(),
            );
        }

        return redirect()->route('residents.index')
            ->with('success', 'Resident registered successfully!');
    }

    /**
     * Display the specified resident profile.
     */
    public function show(Resident $resident, RegistrationCodeSms $sms): View
    {
        Gate::authorize('view', $resident);

        $resident->load(['household', 'certificates', 'user', 'sectors']);

        return view('residents.show', [
            'resident' => $resident,
            'households' => Household::orderBy('household_number')->get(),
            'sectors' => Sector::orderBy('name')->get(),
            'registrationPhoneNumber' => $sms->normalizePhoneNumber($resident->contact_number),
            'registrationSmsConfigured' => $sms->isConfigured(),
        ]);
    }

    /**
     * Show the form for editing the specified resident.
     */
    public function edit(Resident $resident): View
    {
        Gate::authorize('update', $resident);

        $resident->load('sectors');
        $households = Household::orderBy('household_number')->get();
        $sectors = Sector::orderBy('name')->get();

        return view('residents.edit', compact('resident', 'households', 'sectors'));
    }

    /**
     * Update the specified resident in storage.
     */
    public function update(SaveResidentRequest $request, Resident $resident): RedirectResponse
    {
        Gate::authorize('update', $resident);

        $validated = $request->validated();
        $shouldSyncSectors = $request->has('sector_ids') || $request->boolean('_sync_sectors');
        $sectorIds = $validated['sector_ids'] ?? [];
        unset($validated['sector_ids']);

        $validated['is_voter'] = $request->boolean('is_voter');

        $resident->update($validated);

        if ($shouldSyncSectors) {
            $resident->sectors()->sync(
                collect($sectorIds)->mapWithKeys(fn (int|string $id): array => [(int) $id => ['assigned_at' => now()]])->all(),
            );
        }

        if ($request->input('_return_to') === 'residents.show') {
            return redirect()->route('residents.show', $resident)
                ->with('success', 'Resident details updated successfully!');
        }

        return redirect()->route('residents.index')
            ->with('success', 'Resident details updated successfully!');
    }

    /**
     * Remove the specified resident from storage.
     */
    public function destroy(Resident $resident): RedirectResponse
    {
        Gate::authorize('delete', $resident);

        if ($resident->user()->exists() || $resident->serviceRequests()->exists()) {
            return redirect()->route('residents.show', $resident)
                ->with('warning', 'This resident has a linked account or request and cannot be deleted.');
        }

        $resident->delete();

        return redirect()->route('residents.index')
            ->with('success', 'Resident record deleted successfully!');
    }
}
