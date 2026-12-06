const express = require("express");

const {
  getCyberDashboard,
  getCyberDashboardDisplays,
  getCyberReports,
  updateCyberDashboardDisplays,
} = require("../controllers/cyberController");
const { protect } = require("../../middleware/authMiddleware");
const { authorizeBusiness } = require("../../middleware/businessMiddleware");
const { authorizeRoles } = require("../../middleware/roleMiddleware");
const { authorizeModule } = require("../../middleware/moduleMiddleware");

const router = express.Router();
const authorizeCyber = [
  protect,
  authorizeBusiness,
  authorizeModule("cybercafe"),
];

router.get(
  "/:businessId/cyber/dashboard/displays",
  ...authorizeCyber,
  getCyberDashboardDisplays,
);
router.patch(
  "/:businessId/cyber/dashboard/displays",
  ...authorizeCyber,
  updateCyberDashboardDisplays,
);
router.get(
  "/:businessId/cyber/dashboard",
  ...authorizeCyber,
  authorizeRoles("owner", "manager"),
  getCyberDashboard,
);
router.get(
  "/:businessId/cyber/reports",
  ...authorizeCyber,
  authorizeRoles("owner", "manager"),
  getCyberReports,
);

module.exports = router;
