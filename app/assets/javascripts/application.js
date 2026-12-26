// Native forms: preserve confirmation without Turbo or inline scripts.
document.addEventListener("submit", function (event) {
  const form = event.target;
  const button = event.submitter;
  const message = form.dataset.turboConfirm || form.dataset.confirm ||
    (button && (button.dataset.turboConfirm || button.dataset.confirm));
  if (message && !window.confirm(message)) event.preventDefault();
});

// Select only eligible review checkboxes on the current page.
document.addEventListener("click", function (event) {
  const button = event.target.closest("[data-select-review-page]");
  if (!button) return;
  const includeAnnulled = document.getElementById("include_annulled")?.checked;
  const boxes = Array.from(document.querySelectorAll('input[data-review-item][form="publish-batch"]'))
    .filter(box => includeAnnulled || box.dataset.annulled !== "true");
  const mark = boxes.some(box => !box.checked);
  boxes.forEach(box => { box.checked = mark; });
});
