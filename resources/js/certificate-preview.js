export default function initializeCertificatePreview() {
    document.querySelectorAll('[data-certificate-print-url]').forEach(button => {
        if (button.dataset.printBound === 'true') return;
        button.dataset.printBound = 'true';

        button.addEventListener('click', () => {
            const printUrl = button.dataset.certificatePrintUrl;
            const csrf = document.querySelector('meta[name="csrf-token"]')?.getAttribute('content') || '';
            const countBadge = document.querySelector('[data-certificate-print-count]');

            if (printUrl) {
                fetch(printUrl, {
                    method: 'POST',
                    headers: {
                        Accept: 'application/json',
                        'X-CSRF-TOKEN': csrf,
                    },
                    credentials: 'same-origin',
                    keepalive: true,
                })
                    .then(res => (res.ok ? res.json() : null))
                    .then(data => {
                        if (data && countBadge && typeof data.print_count === 'number') {
                            const label = countBadge.querySelector('span') || countBadge;
                            label.textContent = `Printed ${data.print_count}×`;
                        }
                    })
                    .catch(() => {});
            }

            window.print();
        });
    });

    const preview = document.querySelector('[data-certificate-preview]');
    if (!preview) return;

    const scrollRegion = preview.querySelector('.certificate-preview-scroll');
    const sheet = preview.querySelector('.certificate-sheet');
    if (!scrollRegion || !sheet) return;

    let resizeFrame = null;

    function updatePreview() {
        const sheetStyle = getComputedStyle(sheet);
        const width = parseFloat(sheetStyle.width);
        const height = parseFloat(sheetStyle.height);
        const availableWidth = scrollRegion.clientWidth;
        if (!width || !height || !availableWidth) return;

        const scale = Math.min(1, availableWidth / width);
        preview.style.setProperty('--certificate-preview-scale', String(scale));
        preview.style.setProperty('--certificate-preview-width', `${width * scale}px`);
        preview.style.setProperty('--certificate-preview-height', `${height * scale}px`);
    }

    function scheduleUpdate() {
        if (resizeFrame !== null) return;
        resizeFrame = requestAnimationFrame(() => {
            resizeFrame = null;
            updatePreview();
        });
    }

    updatePreview();

    if ('ResizeObserver' in window) {
        const observer = new ResizeObserver(scheduleUpdate);
        observer.observe(scrollRegion);
        observer.observe(sheet);
    } else {
        window.addEventListener('resize', scheduleUpdate);
    }
}
