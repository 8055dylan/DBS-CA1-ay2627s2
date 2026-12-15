// Delete a review and all its comments: DELETE /api/review/delete
// (delete_review stored procedure; comments are removed by ON DELETE CASCADE)

const reviewId = getQueryParam("id");

document.addEventListener("DOMContentLoaded", () => {
  if (!requireLogin()) return;

  if (!reviewId) {
    showMessage("message", "No review selected. Please choose a review from My Reviews.");
    document.getElementById("deleteCard").classList.add("hidden");
    return;
  }
  document.getElementById("deleteBtn").addEventListener("click", deleteReview);
  loadReview();
});

async function loadReview() {
  try {
    const { ok, data } = await api("/api/review/retrieve/all");
    if (!ok) return showMessage("message", data.message || "Failed to load review.");

    const review = data.reviews.find((r) => String(r.reviewId) === String(reviewId));
    if (!review) {
      showMessage("message", "Review not found, or it is not one of your reviews.");
      document.getElementById("deleteCard").classList.add("hidden");
      return;
    }

    document.getElementById("reviewPreview").innerHTML = `
      <div class="preview">
        <div class="name">${escapeHtml(review.productName)}</div>
        ${renderStars(review.rating)}
        <span class="muted"> · Posted ${formatDateTime(review.createdAt)}</span>
        <div class="text">${escapeHtml(review.reviewText)}</div>
      </div>`;

    const count = Number(review.commentCount);
    document.getElementById("warningBox").innerHTML =
      count > 0
        ? `⚠️ Are you sure you want to delete this review? <strong>${count} comment${count !== 1 ? "s" : ""}</strong>
           (including replies) on this review will also be permanently deleted.`
        : "⚠️ Are you sure you want to delete this review? This cannot be undone.";

    document.getElementById("deleteBtn").disabled = false;
  } catch (err) {
    showMessage("message", "Cannot connect to server. Please try again.");
  }
}

async function deleteReview() {
  const btn = document.getElementById("deleteBtn");
  btn.disabled = true;
  btn.textContent = "Deleting...";
  try {
    const { ok, data } = await api("/api/review/delete", { method: "DELETE", body: { reviewId } });
    if (ok) {
      sessionStorage.setItem("flashMessage", data.message);
      window.location.href = "/review/retrieve/all";
      return;
    }
    showMessage("message", data.message || "Failed to delete review.");
  } catch (err) {
    showMessage("message", "Cannot connect to server. Please try again.");
  }
  btn.disabled = false;
  btn.textContent = "Yes, Delete Review";
}
