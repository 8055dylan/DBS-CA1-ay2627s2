const reviewModel = require("../models/reviewModel");
const { handleDbError } = require("../utils/dbError");

// The member id ALWAYS comes from the verified JWT (req.user.id), never from
// the request body, so a member cannot act on behalf of someone else.

// Converts "" / undefined to null so the procedure reports a clear message
const toIntOrNull = (value) =>
  value === undefined || value === null || value === "" ? null : Number(value);

const createReview = async (req, res) => {
  try {
    const { productId, rating, reviewText } = req.body;
    const reviewId = await reviewModel.createReview(
      req.user.id,
      toIntOrNull(productId),
      toIntOrNull(rating),
      reviewText ?? null
    );
    res.status(201).json({ success: true, message: "Review created successfully.", reviewId });
  } catch (err) {
    handleDbError(res, err);
  }
};

const getMyReviews = async (req, res) => {
  try {
    const reviews = await reviewModel.getReviewsByMember(req.user.id);
    res.json({ success: true, reviews });
  } catch (err) {
    handleDbError(res, err);
  }
};

const updateReview = async (req, res) => {
  try {
    const { reviewId, rating, reviewText } = req.body;
    await reviewModel.updateReview(
      req.user.id,
      toIntOrNull(reviewId),
      toIntOrNull(rating),
      reviewText ?? null
    );
    res.json({ success: true, message: "Review updated successfully." });
  } catch (err) {
    handleDbError(res, err);
  }
};

const deleteReview = async (req, res) => {
  try {
    const reviewId = toIntOrNull(req.body.reviewId ?? req.params.id);
    const deletedComments = await reviewModel.deleteReview(req.user.id, reviewId);
    res.json({
      success: true,
      message: `Review deleted successfully along with ${deletedComments} comment(s).`,
      deletedComments,
    });
  } catch (err) {
    handleDbError(res, err);
  }
};

const getReviewableProducts = async (req, res) => {
  try {
    const products = await reviewModel.getReviewableProducts(req.user.id);
    res.json({ success: true, products });
  } catch (err) {
    handleDbError(res, err);
  }
};

module.exports = { createReview, getMyReviews, updateReview, deleteReview, getReviewableProducts };
