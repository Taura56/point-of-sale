const express = require("express");

const { getBusinessSummary } = require("../controllers/dashboardSummaryController");

const { protect } = require("../middleware/authMiddleware");
const { authorizeBusiness } = require("../middleware/businessMiddleware");
const { authorizeRoles } = require("../middleware/roleMiddleware");

const router = express.Router();

// Combined dashboard summary for standalone or Mixed Business accounts.
// Returns combined financial figures and per-module business summaries.
router.get(
  "/:businessId/dashboard/summary",
  protect,
  authorizeBusiness,
  authorizeRoles("owner", "manager"),
  getBusinessSummary
);

module.exports = router;
