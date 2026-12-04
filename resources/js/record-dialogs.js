import { openDialog, closeDialog } from './motion';

export default function initializeRecordDialogs() {
    const initializedDialogs = new WeakSet();

    document.querySelectorAll('[data-household-dialog-trigger], [data-record-dialog-trigger]').forEach(trigger => {
        if (trigger.dataset.recordDialogBound === 'true') return;
        const dialog = document.getElementById(trigger.getAttribute('aria-controls'));

        if (!dialog || typeof dialog.showModal !== 'function') return;
        trigger.dataset.recordDialogBound = 'true';

        function openRecordDialog() {
            const invalidField = dialog.querySelector('[aria-invalid="true"]');
            const focusTarget = invalidField ?? (window.matchMedia('(min-width: 640px)').matches
                ? dialog.querySelector('input:not([type="hidden"]):not(:disabled), select:not(:disabled), textarea:not(:disabled)')
                : dialog.querySelector('[data-dialog-heading]'));

            openDialog(dialog, trigger, focusTarget);
            if (invalidField) invalidField.scrollIntoView({ block: 'center' });
        }

        trigger.addEventListener('click', event => {
            if (event.defaultPrevented || event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;

            event.preventDefault();
            openRecordDialog();
        });

        if (initializedDialogs.has(dialog)) return;
        initializedDialogs.add(dialog);

        if (dialog.hasAttribute('data-open-on-load')) openRecordDialog();
    });
}

let pendingConfirmForm = null;
let pendingConfirmSubmitter = null;
let confirmedFormRef = null;

export function initializeConfirmDialogs() {
    const dialog = document.querySelector('[data-confirm-dialog]');
    if (!dialog || typeof dialog.showModal !== 'function') return;

    const confirmButton = dialog.querySelector('[data-confirm-submit]');

    document.querySelectorAll('form[data-confirm-message]').forEach(form => {
        if (form.dataset.confirmBound === 'true') return;
        form.dataset.confirmBound = 'true';
        form.removeAttribute('onsubmit');
        form.addEventListener('submit', event => {
            if (confirmedFormRef === form) {
                confirmedFormRef = null;
                return;
            }
            event.preventDefault();
            pendingConfirmForm = form;
            pendingConfirmSubmitter = event.submitter;
            dialog.querySelector('[data-dialog-heading]').textContent = form.dataset.confirmTitle;
            dialog.querySelector('[data-confirm-message]').textContent = form.dataset.confirmMessage;
            confirmButton.textContent = form.dataset.confirmLabel;
            openDialog(dialog, pendingConfirmSubmitter ?? document.activeElement);
        });
    });

    if (dialog.dataset.confirmDialogBound === 'true') return;
    dialog.dataset.confirmDialogBound = 'true';

    confirmButton.addEventListener('click', () => {
        if (!pendingConfirmForm) return;
        const form = pendingConfirmForm;
        const submitter = pendingConfirmSubmitter;
        pendingConfirmForm = null;
        pendingConfirmSubmitter = null;
        confirmedFormRef = form;
        if (submitter) {
            form.requestSubmit(submitter);
        } else {
            form.requestSubmit();
        }
        confirmedFormRef = null;
        closeDialog(dialog);
    });

    dialog.addEventListener('close', () => {
        pendingConfirmForm = null;
        pendingConfirmSubmitter = null;
    });
}
