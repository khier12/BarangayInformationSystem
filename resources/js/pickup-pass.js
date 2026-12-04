import { openDialog } from './motion';

export default function initializePickupPass() {
    const dialog = document.querySelector('[data-pickup-pass-dialog]');
    if (!dialog || typeof dialog.showModal !== 'function') return;

    const input = dialog.querySelector('[data-pickup-pass-input]');

    document.querySelectorAll('[data-pickup-pass-trigger]').forEach(trigger => {
        if (trigger.dataset.pickupTriggerBound === 'true') return;
        trigger.dataset.pickupTriggerBound = 'true';
        trigger.addEventListener('click', event => {
            event.preventDefault();
            openDialog(dialog, trigger, input);
            input?.select();
        });
    });

    if (dialog.dataset.pickupDialogBound === 'true') return;
    dialog.dataset.pickupDialogBound = 'true';

    const lookupUrl = dialog.dataset.lookupUrl;
    const form = dialog.querySelector('[data-pickup-pass-form]');
    const submitBtn = dialog.querySelector('[data-pickup-pass-submit]');
    const feedback = dialog.querySelector('[data-pickup-feedback]');
    const resultWrap = dialog.querySelector('[data-pickup-result]');
    const cameraToggle = dialog.querySelector('[data-pickup-camera-toggle]');
    const cameraWrap = dialog.querySelector('[data-pickup-camera-wrap]');
    const cameraStop = dialog.querySelector('[data-pickup-camera-stop]');
    const cameraStatus = dialog.querySelector('[data-pickup-camera-status]');
    const video = dialog.querySelector('[data-pickup-video]');

    let mediaStream = null;
    let scanFrame = null;
    let scanning = false;

    const showFeedback = (message, tone = 'info') => {
        feedback.textContent = message;
        feedback.className = `pickup-pass-feedback pickup-pass-feedback-${tone}`;
        feedback.hidden = false;
    };

    const clearFeedback = () => {
        feedback.hidden = true;
        feedback.textContent = '';
    };

    const stopCamera = () => {
        scanning = false;
        if (scanFrame !== null) {
            window.cancelAnimationFrame(scanFrame);
            scanFrame = null;
        }
        if (mediaStream) {
            mediaStream.getTracks().forEach(track => track.stop());
            mediaStream = null;
        }
        if (video) {
            video.srcObject = null;
        }
        cameraWrap.hidden = true;
    };

    const renderRow = (label, value) => {
        const row = document.createElement('div');
        row.className = 'pickup-pass-meta-row';
        const dt = document.createElement('span');
        dt.textContent = label;
        const dd = document.createElement('strong');
        dd.textContent = value;
        row.append(dt, dd);
        return row;
    };

    const renderResult = data => {
        resultWrap.replaceChildren();

        const isReleased = Boolean(data.is_released);
        const isReady = Boolean(data.certificate_url) && !isReleased;
        const isAwaiting = data.status === 'Awaiting Payment';
        const isDeclined = data.status === 'Declined';
        const tone = isReleased ? 'danger' : (isReady ? 'success' : (isDeclined ? 'danger' : 'warning'));

        const banner = document.createElement('div');
        banner.className = `pickup-pass-banner pickup-pass-banner-${tone}`;

        const title = document.createElement('strong');
        title.textContent = isReleased
            ? 'ALREADY RELEASED / CLAIMED'
            : (isReady
                ? 'Verified — Ready for Release'
                : (isAwaiting ? 'Payment Required Before Release' : (isDeclined ? 'Request Declined' : 'Pending Staff Review')));

        const badge = document.createElement('span');
        badge.className = 'pickup-pass-status-pill';
        badge.textContent = isReleased ? 'Already Claimed' : (isReady ? 'For Pickup' : data.status);

        banner.append(title, badge);
        resultWrap.append(banner);

        if (isReleased) {
            const warn = document.createElement('div');
            warn.className = 'pickup-pass-duplicate-alert';
            warn.textContent = `Duplicate claim warning: This document was already handed over on ${data.released_at || 'an earlier date'}. Require a new request for another copy.`;
            resultWrap.append(warn);
        }

        const meta = document.createElement('div');
        meta.className = 'pickup-pass-meta';
        meta.append(
            renderRow('Resident', data.resident_name),
            renderRow('Document', data.document_type),
        );
        if (data.certificate_control) {
            meta.append(renderRow('Control #', data.certificate_control));
        }
        if (data.request_reference) {
            meta.append(renderRow('Request Ref', data.request_reference));
        }
        if (data.purpose) {
            meta.append(renderRow('Purpose', data.purpose));
        }
        meta.append(renderRow('Payment', `${data.payment_method} · ${data.payment_status} (${data.fee_label})`));
        if (data.receipt_number) {
            meta.append(renderRow('Receipt / OR #', data.receipt_number));
        }
        if (data.date_issued) {
            meta.append(renderRow('Date Issued', data.date_issued));
        }
        if (data.certificate_url) {
            const prints = Number(data.print_count || 0);
            meta.append(renderRow('Print History', prints > 0 ? `Printed ${prints}×${data.last_printed_at ? ` (${data.last_printed_at})` : ''}` : 'Not printed yet'));
        }
        if (isReleased) {
            meta.append(renderRow('Released On', data.released_at || 'Recorded'));
            if (data.claimed_by) meta.append(renderRow('Claimed By', data.claimed_by));
            if (data.released_by) meta.append(renderRow('Released By', data.released_by));
        }
        resultWrap.append(meta);

        if (isReady && data.release_url) {
            const releaseBox = document.createElement('form');
            releaseBox.className = 'pickup-pass-release-box';

            const label = document.createElement('label');
            label.className = 'pickup-pass-release-label';
            label.textContent = 'Claimed by (Resident or Authorized Representative)';

            const claimRow = document.createElement('div');
            claimRow.className = 'pickup-pass-input-row';

            const claimInput = document.createElement('input');
            claimInput.type = 'text';
            claimInput.className = 'form-control';
            claimInput.maxLength = 150;
            claimInput.value = data.resident_name || '';
            claimInput.placeholder = 'Full name of claimant';

            const releaseBtn = document.createElement('button');
            releaseBtn.type = 'submit';
            releaseBtn.className = 'button button-primary';
            releaseBtn.textContent = 'Mark as Released';

            claimRow.append(claimInput, releaseBtn);
            releaseBox.append(label, claimRow);

            releaseBox.addEventListener('submit', async event => {
                event.preventDefault();
                releaseBtn.disabled = true;
                releaseBtn.textContent = 'Saving…';
                clearFeedback();

                try {
                    const csrf = document.querySelector('meta[name="csrf-token"]')?.getAttribute('content') || '';
                    const res = await fetch(data.release_url, {
                        method: 'POST',
                        headers: {
                            Accept: 'application/json',
                            'Content-Type': 'application/json',
                            'X-CSRF-TOKEN': csrf,
                        },
                        credentials: 'same-origin',
                        body: JSON.stringify({ claimed_by: claimInput.value.trim() }),
                    });
                    const payload = await res.json();
                    if (res.ok || res.status === 409) {
                        showFeedback(payload.message || 'Release status updated.', res.ok ? 'info' : 'warning');
                        renderResult({
                            ...data,
                            is_released: true,
                            release_url: null,
                            released_at: payload.released_at || data.released_at,
                            released_by: payload.released_by || data.released_by,
                            claimed_by: payload.claimed_by || claimInput.value.trim(),
                        });
                    } else {
                        showFeedback(payload.message || 'Could not mark certificate as released.', 'danger');
                        releaseBtn.disabled = false;
                        releaseBtn.textContent = 'Mark as Released';
                    }
                } catch {
                    showFeedback('Connection error while recording release.', 'danger');
                    releaseBtn.disabled = false;
                    releaseBtn.textContent = 'Mark as Released';
                }
            });

            resultWrap.append(releaseBox);
        }

        const actions = document.createElement('div');
        actions.className = 'pickup-pass-actions';

        if (data.certificate_url) {
            const printLink = document.createElement('a');
            printLink.href = data.certificate_url;
            printLink.className = isReleased ? 'pickup-pass-secondary-btn' : 'button button-primary';
            printLink.textContent = isReleased
                ? `View Released Record (${data.certificate_control || 'Certificate'})`
                : `View & Print ${data.certificate_control || 'Certificate'}`;
            actions.append(printLink);
        }

        if (data.request_url) {
            const reqLink = document.createElement('a');
            reqLink.href = data.request_url;
            reqLink.className = data.certificate_url ? 'pickup-pass-secondary-btn' : 'button button-primary';
            reqLink.textContent = isAwaiting ? 'Open Request & Record Payment' : 'Open Request Details';
            actions.append(reqLink);
        }

        resultWrap.append(actions);
        resultWrap.hidden = false;
    };

    const runLookup = async rawCode => {
        const code = String(rawCode || '').trim();
        if (!code) return;

        clearFeedback();
        resultWrap.hidden = true;
        submitBtn.disabled = true;

        try {
            const response = await fetch(`${lookupUrl}?code=${encodeURIComponent(code)}`, {
                headers: { Accept: 'application/json' },
                credentials: 'same-origin',
                signal: AbortSignal.timeout(12000),
            });

            if (!response.ok) {
                showFeedback('Unable to verify right now. Please refresh and try again.', 'danger');
                return;
            }

            const data = await response.json();
            if (!data.found) {
                showFeedback(data.message || 'No matching record found.', 'warning');
                return;
            }

            renderResult(data);
        } catch {
            showFeedback('Connection error while looking up this pass. Please try again.', 'danger');
        } finally {
            submitBtn.disabled = false;
        }
    };

    form.addEventListener('submit', event => {
        event.preventDefault();
        stopCamera();
        runLookup(input.value);
    });

    cameraStop?.addEventListener('click', stopCamera);
    dialog.addEventListener('close', stopCamera);

    cameraToggle?.addEventListener('click', async () => {
        if (scanning) {
            stopCamera();
            return;
        }

        clearFeedback();
        if (!navigator.mediaDevices?.getUserMedia) {
            showFeedback('Camera access is unavailable on this browser. Type the Request #, Certificate #, or Receipt # above, or use a USB QR scanner.', 'info');
            return;
        }

        if (!('BarcodeDetector' in window)) {
            showFeedback('This browser does not support built-in QR camera scanning. Use Chrome/Edge, a USB QR scanner, or type the Request # / Certificate # above.', 'info');
            return;
        }

        try {
            const detector = new window.BarcodeDetector({ formats: ['qr_code'] });
            mediaStream = await navigator.mediaDevices.getUserMedia({
                video: { facingMode: { ideal: 'environment' } },
                audio: false,
            });
            video.srcObject = mediaStream;
            await video.play();
            cameraWrap.hidden = false;
            cameraStatus.textContent = "Point the camera at the resident's Digital QR Pickup Pass…";
            scanning = true;

            const detectLoop = async () => {
                if (!scanning) return;
                try {
                    const barcodes = await detector.detect(video);
                    if (barcodes.length > 0 && barcodes[0].rawValue) {
                        const value = barcodes[0].rawValue.trim();
                        input.value = value;
                        stopCamera();
                        runLookup(value);
                        return;
                    }
                } catch {
                    // Ignore transient frame decode errors
                }
                scanFrame = window.requestAnimationFrame(detectLoop);
            };

            scanFrame = window.requestAnimationFrame(detectLoop);
        } catch {
            stopCamera();
            showFeedback('Camera permission was denied or no webcam was found. Type the Request #, Certificate #, or Receipt # above instead.', 'warning');
        }
    });
}
