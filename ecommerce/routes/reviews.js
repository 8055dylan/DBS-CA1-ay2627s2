const express = require("express");
const router = express.Router();
const reviewController = require("../controllers/reviewController");
const { verifyToken } = require("../middleware/auth");

// Every review route requires a logged-in member
router.use(verifyToken);

router.post("/create", reviewController.createReview);
router.get("/retrieve/all", reviewController.getMyReviews);
router.get("/reviewable-products", reviewController.getReviewableProducts);
router.put("/update", reviewController.updateReview);
router.delete("/delete", reviewController.deleteReview);

module.exports = router;
