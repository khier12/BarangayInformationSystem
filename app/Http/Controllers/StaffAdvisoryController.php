<?php

namespace App\Http\Controllers;

use App\Http\Requests\StoreBarangayAdvisoryRequest;
use App\Jobs\SendBarangayAdvisoryEmailBlast;
use App\Models\BarangayAdvisory;
use App\Models\User;
use App\Support\CivicAdvisoryAutoPublisher;
use App\Support\CivicSafetyMonitor;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\View\View;

class StaffAdvisoryController extends Controller
{
    public function index(CivicSafetyMonitor $monitor): View
    {
        $civicSafety = $monitor->snapshot();
        $advisories = BarangayAdvisory::query()
            ->with('publisher')
            ->latest('published_at')
            ->latest('id')
            ->paginate(15);

        $activeCount = BarangayAdvisory::query()->active()->count();
        $verifiedResidentEmailCount = User::query()
            ->where('role', 'resident')
            ->whereNotNull('resident_id')
            ->whereNotNull('email')
            ->where('email', '!=', '')
            ->count();

        $presets = $this->quickPresets();

        return view('advisories.index', compact(
            'civicSafety',
            'advisories',
            'activeCount',
            'verifiedResidentEmailCount',
            'presets',
        ));
    }

    public function store(StoreBarangayAdvisoryRequest $request): RedirectResponse
    {
        $validated = $request->validated();
        $durationHours = isset($validated['duration_hours']) ? (int) $validated['duration_hours'] : 18;
        $sendEmailBlast = (bool) ($validated['send_email_blast'] ?? false);

        $advisory = DB::transaction(function () use ($request, $validated, $durationHours, $sendEmailBlast): BarangayAdvisory {
            $advisory = BarangayAdvisory::create([
                'title' => trim($validated['title']),
                'category' => $validated['category'],
                'severity' => $validated['severity'],
                'message' => trim($validated['message']),
                'affected_scope' => filled($validated['affected_scope'] ?? null) ? trim((string) $validated['affected_scope']) : null,
                'source_label' => filled($validated['source_label'] ?? null) ? trim((string) $validated['source_label']) : 'Barangay Kay-Anlog Hall',
                'source_url' => filled($validated['source_url'] ?? null) ? trim((string) $validated['source_url']) : null,
                'is_active' => true,
                'is_auto_suggested' => (bool) ($validated['is_auto_suggested'] ?? false),
                'published_by' => $request->user()->id,
                'published_at' => now(),
                'expires_at' => now()->addHours($durationHours),
            ]);

            if ($sendEmailBlast) {
                SendBarangayAdvisoryEmailBlast::dispatch($advisory->id)
                    ->onConnection('deferred')
                    ->afterCommit();
            }

            return $advisory;
        });

        return redirect()->route('advisories.index')
            ->with('success', $sendEmailBlast
                ? "Advisory \"{$advisory->title}\" is now live on Web & Mobile and email alerts are being sent to verified residents."
                : "Advisory \"{$advisory->title}\" is now live on the Public Portal, Resident Dashboard, and Mobile App.");
    }

    public function refresh(CivicSafetyMonitor $monitor): RedirectResponse
    {
        $snapshot = $monitor->snapshot(forceRefresh: true);
        $autoCount = (int) ($snapshot['auto_published_count'] ?? 0);

        return redirect()->route('advisories.index')
            ->with('success', $autoCount > 0
                ? "Live feeds scanned — {$autoCount} new civic alert(s) auto-detected and published automatically."
                : 'Live weather, heat index, Taal Vog air quality, USGS earthquake, and Calamba/Laguna social & news feeds scanned. No new alerts triggered.');
    }

    public function simulate(Request $request, CivicAdvisoryAutoPublisher $autoPublisher): RedirectResponse
    {
        $validated = $request->validate([
            'scenario' => ['required', 'string', 'in:social_suspension,heat_danger,taal_vog'],
            'send_email_blast' => ['nullable', 'boolean'],
        ]);

        $advisory = $autoPublisher->simulateScenario(
            $validated['scenario'],
            (bool) ($validated['send_email_blast'] ?? false),
        );

        return redirect()->route('advisories.index')
            ->with('success', "Auto-detection pipeline simulated: \"{$advisory->title}\" was auto-published live to Web & Mobile.");
    }

    public function toggle(BarangayAdvisory $advisory): RedirectResponse
    {
        $nextActive = ! $advisory->is_active;
        $updates = ['is_active' => $nextActive];
        if ($nextActive && $advisory->expires_at?->isPast()) {
            $updates['expires_at'] = now()->addHours(12);
        }

        $advisory->update($updates);

        return redirect()->route('advisories.index')
            ->with('success', $nextActive
                ? 'Advisory reactivated and visible to residents.'
                : 'Advisory archived and hidden from active banners.');
    }

    public function destroy(BarangayAdvisory $advisory): RedirectResponse
    {
        $advisory->delete();

        return redirect()->route('advisories.index')
            ->with('success', 'Advisory removed.');
    }

    /** @return list<array<string, string|int>> */
    private function quickPresets(): array
    {
        return [
            [
                'label' => 'Walang Pasok — Extreme Heat',
                'title' => 'WALANG PASOK: Shift to Modular Learning Due to Extreme Heat Index',
                'category' => BarangayAdvisory::CATEGORY_CLASS_SUSPENSION,
                'severity' => BarangayAdvisory::SEVERITY_DANGER,
                'affected_scope' => 'All Levels (Public & Private) · Brgy. Kay-Anlog / Calamba City',
                'source_label' => 'Calamba City LGU / PAGASA Heat Index Advisory',
                'duration_hours' => 18,
                'message' => 'In-person classes are suspended and shifted to Alternative Delivery Mode (modular/online) due to Danger-level heat index forecast across Calamba City. Parents and students are advised to stay indoors, keep hydrated, and monitor further Barangay Kay-Anlog updates.',
            ],
            [
                'label' => 'Walang Pasok — Heavy Rain / Typhoon',
                'title' => 'WALANG PASOK: Class Suspension Due to Heavy Rainfall & Inclement Weather',
                'category' => BarangayAdvisory::CATEGORY_CLASS_SUSPENSION,
                'severity' => BarangayAdvisory::SEVERITY_DANGER,
                'affected_scope' => 'All Levels · Brgy. Kay-Anlog / Calamba City',
                'source_label' => 'Calamba City LGU / CDRRMO Advisory',
                'duration_hours' => 24,
                'message' => 'Classes at all levels are suspended due to continuous heavy rainfall and flood risk. Residents in low-lying puroks are urged to secure belongings and contact the 24/7 Barangay Action Desk or Tanod Patrol for immediate rescue assistance.',
            ],
            [
                'label' => 'Taal Vog Health Advisory',
                'title' => 'Taal Vog Alert: Wear N95 Mask & Limit Outdoor Activity',
                'category' => BarangayAdvisory::CATEGORY_TAAL_VOG,
                'severity' => BarangayAdvisory::SEVERITY_WARNING,
                'affected_scope' => 'All Residents (Children, Seniors & Asthmatic) · Brgy. Kay-Anlog',
                'source_label' => 'PHIVOLCS / Barangay Health Center',
                'duration_hours' => 24,
                'message' => 'Elevated sulfur dioxide (SO₂) and hazy volcanic smog from Taal Volcano have been detected near Calamba. Keep windows closed, drink plenty of water, wear an N95 mask outdoors, and visit the Barangay Health Center if experiencing throat or breathing irritation.',
            ],
            [
                'label' => 'Earthquake Safety Check',
                'title' => 'Earthquake Safety Advisory: Stay Alert for Aftershocks',
                'category' => BarangayAdvisory::CATEGORY_EARTHQUAKE,
                'severity' => BarangayAdvisory::SEVERITY_WARNING,
                'affected_scope' => 'All Households & Schools · Brgy. Kay-Anlog',
                'source_label' => 'USGS / PHIVOLCS / Barangay Kay-Anlog DRRM',
                'duration_hours' => 12,
                'message' => 'Following a nearby earthquake felt in Laguna, residents are advised to inspect homes for structural cracks, prepare emergency go-bags, stay clear of damaged power lines, and report urgent hazards via Online Sumbong or the Barangay Hotline.',
            ],
        ];
    }
}
