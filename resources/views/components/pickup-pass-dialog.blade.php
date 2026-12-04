<x-dialog id="pickup-pass-dialog" title="Verify pickup pass" description="Scan a resident QR pass or enter a Request #, Certificate #, or Receipt #." icon="qr-code" class="pickup-pass-dialog" data-pickup-pass-dialog data-lookup-url="{{ route('pickup-pass.lookup') }}">
    <div class="pickup-pass-body">
        <form class="pickup-pass-form" data-pickup-pass-form>
            <div class="pickup-pass-input-row">
                <input
                    type="text"
                    name="code"
                    class="form-control"
                    placeholder="REQ-2026-0015, #CERT-0021, or Receipt #"
                    autocomplete="off"
                    required
                    data-pickup-pass-input
                >
                <button type="submit" class="button button-primary" data-pickup-pass-submit>
                    <i data-lucide="search" aria-hidden="true"></i>
                    <span>Verify</span>
                </button>
            </div>
            <div class="pickup-pass-toolbar">
                <button type="button" class="pickup-pass-camera-btn" data-pickup-camera-toggle>
                    <i data-lucide="camera" aria-hidden="true"></i>
                    <span>Scan QR with camera</span>
                </button>
                <span class="pickup-pass-tip">USB QR scanners also work directly in the box above.</span>
            </div>
        </form>

        <div class="pickup-pass-camera" data-pickup-camera-wrap hidden>
            <div class="pickup-pass-video-frame">
                <video playsinline muted data-pickup-video></video>
                <div class="pickup-pass-reticle" aria-hidden="true"></div>
            </div>
            <div class="pickup-pass-camera-bar">
                <span data-pickup-camera-status>Point the camera at the resident's Digital QR Pickup Pass…</span>
                <button type="button" class="pickup-pass-camera-stop" data-pickup-camera-stop>Stop camera</button>
            </div>
        </div>

        <div class="pickup-pass-feedback" data-pickup-feedback role="status" aria-live="polite" hidden></div>
        <div class="pickup-pass-result" data-pickup-result hidden></div>
    </div>
</x-dialog>
