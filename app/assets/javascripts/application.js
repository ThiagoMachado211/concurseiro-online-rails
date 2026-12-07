// Native forms: preserve confirmation without Turbo or inline scripts.
document.addEventListener("submit", function (event) {
  const form = event.target;
  const button = event.submitter;
  const message = form.dataset.turboConfirm || form.dataset.confirm ||
    (button && (button.dataset.turboConfirm || button.dataset.confirm));
  if (message && !window.confirm(message)) event.preventDefault();
});
