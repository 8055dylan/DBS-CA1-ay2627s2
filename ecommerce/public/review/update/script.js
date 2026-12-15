// Update a review: PUT /api/review/update  (update_review stored procedure)

const RATING_TEXT = { 1: "Terrible", 2: "Poor", 3: "Average", 4: "Good", 5: "Excellent" };
const reviewId = getQueryParam("id");

document.addEventListener("DOMContentLoaded", () => {
  if (!requireLogin()) return;

  if (!reviewId) {
    showMessage("message", "No review selected. Please choose a review from My Reviews.");
    document.getElementById("updateForm").classList.add("hidden");
    return;
  }

  document.querySelectorAll('input[name="rating"]').forEach((radio) =>
    radio.addEventListener("change", () => setRatingText(radio.value))
  );
  const textArea = document.getElementById("reviewText");
  textArea.addEventListener("input", updateCounter);
  document.getElementById("updateForm").addEventListener("submit", submitUpdate);

  loadReview();
});

function setRatingText(value) {
  document.getElementById("ratingText").textContent = `${value} – ${RATING_TEXT[value]}`;
}

function updateCounter() {
  const len = document.getElementById("reviewText").value.trim().length;
  const counter = document.getElementById("charCount");
  counter.textContent = `${len} / 1000`;
  counter.classList.toggle("over", len > 1000);
}

// Retrieving a single review is not required, so the review is taken
// from the member's own list (get_reviews) — which also proves ownership.
async function loadReview() {
  try {
    const { ok, data } = await api("/api/review/retrieve/all");
    if (!ok) return showMessage("message", data.message || "Failed to load review.");

    const review = data.reviews.find((r) => String(r.reviewId) === String(reviewId));
    if (!review) {
      showMessage("message", "Review not found, or it is not one of your reviews.");
      document.getElementById("updateForm").classList.add("hidden");
      document.getElementById("productSummary").classList.add("hidden");
      return;
    }

    document.getElementById("productSummary").innerHTML = `
      <div class="name">${escapeHtml(review.productName)}</div>
      <span class="badge">${escapeHtml(review.productType || "Bottle")}</span>
      <span class="muted"> · Posted ${formatDateTime(review.createdAt)}</span>`;

    const radio = document.getElementById(`star${review.rating}`);
    if (radio) radio.checked = true;
    setRatingText(review.rating);
    document.getElementById("reviewText").value = review.reviewText;
    document.getElementById("editedInfo").textContent = review.isEdited
      ? `Last edited ${formatDateTime(review.updatedAt)}`
      : "";
    updateCounter();
  } catch (err) {
    showMessage("message", "Cannot connect to server. Please try again.");
  }
}

async function submitUpdate(e) {
  e.preventDefault();
  hideMessage("message");

  const ratingEl = document.querySelector('input[name="rating"]:checked');
  const reviewText = document.getElementById("reviewText").value;
  const btn = document.getElementById("submitBtn");

  btn.disabled = true;
  btn.textContent = "Saving...";
  try {
    const { ok, data } = await api("/api/review/update", {
      method: "PUT",
      body: { reviewId, rating: ratingEl ? ratingEl.value : null, reviewText },
    });
    if (ok) {
      sessionStorage.setItem("flashMessage", data.message);
      window.location.href = "/review/retrieve/all";
      return;
    }
    showMessage("message", data.message || "Failed to update review.");
  } catch (err) {
    showMessage("message", "Cannot connect to server. Please try again.");
  }
  btn.disabled = false;
  btn.textContent = "Save Changes";
}
