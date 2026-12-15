// Create a new review: POST /api/review/create
// Validation (purchase check, rating range, duplicate review...) is done by the
// create_review stored procedure; its message is shown to the member here.

const RATING_TEXT = { 1: "Terrible", 2: "Poor", 3: "Average", 4: "Good", 5: "Excellent" };

document.addEventListener("DOMContentLoaded", () => {
  if (!requireLogin()) return;

  setupRatingAndCounter();
  loadProducts();
  document.getElementById("reviewForm").addEventListener("submit", submitReview);
});

function setupRatingAndCounter() {
  document.querySelectorAll('input[name="rating"]').forEach((radio) =>
    radio.addEventListener("change", () => {
      document.getElementById("ratingText").textContent = `${radio.value} – ${RATING_TEXT[radio.value]}`;
    })
  );
  const textArea = document.getElementById("reviewText");
  const counter = document.getElementById("charCount");
  textArea.addEventListener("input", () => {
    const len = textArea.value.trim().length;
    counter.textContent = `${len} / 1000`;
    counter.classList.toggle("over", len > 1000);
  });
}

// Products the member bought in completed orders come first; every other
// product is still listed so the database rule can explain why it is blocked.
async function loadProducts() {
  const select = document.getElementById("productId");
  try {
    const [reviewable, all] = await Promise.all([
      api("/api/review/reviewable-products"),
      api("/api/product/retrieve/all"),
    ]);
    if (!reviewable.ok || !all.ok) {
      showMessage("message", reviewable.data.message || all.data.message || "Failed to load products.");
      return;
    }

    const purchased = reviewable.data.products;
    const purchasedIds = new Set(purchased.map((p) => p.productId));
    const others = all.data.products.filter((p) => !purchasedIds.has(p.id));

    const purchasedOptions = purchased
      .map((p) => {
        const reviewed = p.reviewId !== null;
        return `<option value="${p.productId}" ${reviewed ? "disabled" : ""}>
          ${escapeHtml(p.productName)}${reviewed ? " (already reviewed)" : ""}
        </option>`;
      })
      .join("");

    const otherOptions = others
      .map((p) => `<option value="${p.id}">${escapeHtml(p.name)}</option>`)
      .join("");

    select.innerHTML = `
      <option value="">-- Select a product --</option>
      <optgroup label="Purchased (completed orders)">${purchasedOptions || "<option disabled>None yet</option>"}</optgroup>
      <optgroup label="Other products">${otherOptions}</optgroup>`;

    // Pre-select the product chosen on the products page
    const selectedId = getQueryParam("productId") || localStorage.getItem("selectedProductId");
    if (selectedId) {
      const opt = select.querySelector(`option[value="${CSS.escape(selectedId)}"]`);
      if (opt && !opt.disabled) select.value = selectedId;
      else if (opt && opt.disabled) {
        showMessage("message", "You have already reviewed this product. You can update it from My Reviews.", "info");
      }
      localStorage.removeItem("selectedProductId");
      localStorage.removeItem("selectedProductName");
    }
  } catch (err) {
    showMessage("message", "Cannot connect to server. Please try again.");
  }
}

async function submitReview(e) {
  e.preventDefault();
  hideMessage("message");

  const productId = document.getElementById("productId").value;
  const ratingEl = document.querySelector('input[name="rating"]:checked');
  const reviewText = document.getElementById("reviewText").value;
  const btn = document.getElementById("submitBtn");

  btn.disabled = true;
  btn.textContent = "Submitting...";
  try {
    const { ok, data } = await api("/api/review/create", {
      method: "POST",
      body: { productId, rating: ratingEl ? ratingEl.value : null, reviewText },
    });
    if (ok) {
      showMessage("message", `${data.message} Redirecting to My Reviews...`, "success");
      setTimeout(() => (window.location.href = "/review/retrieve/all"), 1200);
      return;
    }
    showMessage("message", data.message || "Failed to create review.");
  } catch (err) {
    showMessage("message", "Cannot connect to server. Please try again.");
  }
  btn.disabled = false;
  btn.textContent = "Submit Review";
}
