export default function initializeLiveRefresh(onRefresh = () => {}) {
    document.querySelectorAll('[data-live-refresh]').forEach(container => {
        if (container.dataset.liveRefreshBound === 'true') return;
        container.dataset.liveRefreshBound = 'true';

        const statusUrl = container.dataset.liveRefresh;
        const intervalMs = Math.max(2500, Number(container.dataset.liveInterval || 4000));
        let currentSignature = container.dataset.liveSignature || '';
        let timer = null;
        let stopped = false;

        const schedule = (delay = intervalMs) => {
            if (stopped) return;
            window.clearTimeout(timer);
            timer = window.setTimeout(poll, delay);
        };

        const isEditingInside = () => {
            if (document.querySelector('dialog[open]')) return true;
            if (container.querySelector('details[open]')) return true;
            const active = document.activeElement;
            if (!active || !container.contains(active)) return false;
            return ['INPUT', 'TEXTAREA', 'SELECT'].includes(active.tagName);
        };

        const swapContainer = async (nextSignature, done) => {
            const pageResponse = await fetch(window.location.href, {
                headers: { Accept: 'text/html', 'X-Requested-With': 'XMLHttpRequest' },
                credentials: 'same-origin',
                cache: 'no-store',
                signal: AbortSignal.timeout(15000),
            });
            if (stopped || !pageResponse.ok || pageResponse.redirected) return false;

            const html = await pageResponse.text();
            if (stopped) return false;

            const doc = new DOMParser().parseFromString(html, 'text/html');
            const targetKey = container.dataset.liveTarget;
            const fresh = targetKey
                ? doc.querySelector(`[data-live-target="${targetKey}"]`)
                : doc.querySelector('[data-live-refresh]');
            if (!fresh) return false;

            container.innerHTML = fresh.innerHTML;
            currentSignature = fresh.dataset.liveSignature || nextSignature;
            container.dataset.liveSignature = currentSignature;
            onRefresh();

            if (done || !fresh.hasAttribute('data-live-refresh')) {
                stopped = true;
                window.clearTimeout(timer);
            }
            return true;
        };

        const poll = async () => {
            if (stopped) return;
            if (document.hidden) {
                schedule(intervalMs);
                return;
            }

            try {
                const response = await fetch(statusUrl, {
                    headers: { Accept: 'application/json' },
                    credentials: 'same-origin',
                    cache: 'no-store',
                    signal: AbortSignal.timeout(12000),
                });
                if (stopped) return;

                if (response.status === 401 || response.status === 403 || response.redirected) {
                    stopped = true;
                    return;
                }

                if (response.ok) {
                    const data = await response.json();
                    if (stopped) return;

                    const nextSignature = String(data.signature || '');
                    const done = data.done === true;

                    if (nextSignature && nextSignature !== currentSignature) {
                        if (!isEditingInside() || done) {
                            await swapContainer(nextSignature, done);
                        }
                    } else if (done) {
                        stopped = true;
                        return;
                    }
                }
            } catch {
                // Retry quietly on transient network hiccups
            }

            schedule(intervalMs);
        };

        const handleVisibility = () => {
            if (!document.hidden && !stopped) {
                schedule(400);
            }
        };

        document.addEventListener('visibilitychange', handleVisibility);
        window.addEventListener('pagehide', () => {
            stopped = true;
            window.clearTimeout(timer);
            document.removeEventListener('visibilitychange', handleVisibility);
        }, { once: true });

        schedule(intervalMs);
    });
}
