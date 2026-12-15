// Retrieve all of the logged-in member's reviews: GET /api/review/retrieve/all
// (calls the get_reviews database function)

let myReviews = [];

document.addEventListener("DOMContentLoaded", () => {
  if (!requireLogin()) return;
  document.getElementById("sortReviews").addEventListener("change", () => renderReviews());
  loadReviews();

  // Show a message passed from the update/delete pages
  const flash = sessionStorage.getItem("flashMessage");
  if (flash) {
    showMessage("message", flash, "success");
    sessionStorage.removeItem("flashMessage");
  }
});

async function loadReviews() {
  try {
    const { ok, data } = await api("/api/review/retrieve/all");
    if (!ok) {
      showMessage("message", data.message || "Failed to load reviews.");
      return;
    }
    myReviews = data.reviews;
    renderReviews();
  } catch (err) {
    showMessage("message", "Cannot connect to server. Please try again.");
  }
}

function renderReviews() {
  const list = document.getElementById("reviewList");
  const countEl = document.getElementById("reviewCount");
  countEl.textContent = `${myReviews.length} review${myReviews.length !== 1 ? "s" : ""}`;

  if (myReviews.length === 0) {
    list.innerHTML = `
      <div class="empty-state card">
        <div class="icon">📝</div>
        <h3>You have not written any reviews yet</h3>
        <p>Products from your completed orders can be reviewed.</p><br/>
        <a href="/review/create" class="btn btn-primary">Write your first review</a>
      </div>`;
    return;
  }

  const sort = document.getElementById("sortReviews").value;
  const sorted = [...myReviews];
  if (sort === "rating-desc") sorted.sort((a, b) => b.rating - a.rating);
  else if (sort === "rating-asc") sorted.sort((a, b) => a.rating - b.rating);
  else if (sort === "comments") sorted.sort((a, b) => b.commentCount - a.commentCount);

  list.innerHTML = sorted
    .map(
      (r) => `
      <div class="review-card">
        <div class="review-head">
          <div>
            <div class="review-product">
              <a href="/product/retrieve?id=${r.productId}">${escapeHtml(r.productName)}</a>
            </div>
            <span class="badge">${escapeHtml(r.productType || "Bottle")}</span>
          </div>
          ${renderStars(r.rating)}
        </div>
        <div class="review-text">${escapeHtml(r.reviewText)}</div>
        <div class="review-foot">
          <span class="muted">
            Posted ${formatDateTime(r.createdAt)}
            ${r.isEdited ? ` · Edited ${formatDateTime(r.updatedAt)}` : ""}
            · 💬 ${r.commentCount} comment${Number(r.commentCount) !== 1 ? "s" : ""}
          </span>
          <div class="review-actions">
            <a class="btn btn-warning btn-sm" href="/review/update?id=${r.reviewId}">✏️ Update</a>
            <a class="btn btn-danger btn-sm" href="/review/delete?id=${r.reviewId}">🗑️ Delete</a>
          </div>
        </div>
      </div>`
    )
    .join("");
}
