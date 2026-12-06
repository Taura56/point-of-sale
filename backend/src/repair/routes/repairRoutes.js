const express = require("express");

const {
  createRepairJob,
  getRepairJobs,
  updateRepairJob,
  getRepairDashboard,
  getRepairReports,
} = require("../controllers/repairController");

const { protect } = require("../../middleware/authMiddleware");
const { authorizeBusiness } = require("../../middleware/businessMiddleware");
const { authorizeRoles } = require("../../middleware/roleMiddleware");
const { authorizeModule } = require("../../middleware/moduleMiddleware");

const router = express.Router();

router.get(
  "/:businessId/repair/dashboard",
  protect,
  authorizeBusiness,
  authorizeModule("phone_repair"),
  authorizeRoles("owner", "manager"),
  getRepairDashboard,
);

router.get(
  "/:businessId/repair/reports",
  protect,
  authorizeBusiness,
  authorizeModule("phone_repair"),
  authorizeRoles("owner", "manager"),
  getRepairReports,
);

router.post(
  "/:businessId/repairs",
  protect,
  authorizeBusiness,
  authorizeModule("phone_repair"),
  authorizeRoles("owner", "manager", "employee"),
  createRepairJob,
);

router.get(
  "/:businessId/repairs",
  protect,
  authorizeBusiness,
  authorizeModule("phone_repair"),
  authorizeRoles("owner", "manager", "employee"),
  getRepairJobs,
);

router.patch(
  "/:businessId/repairs/:jobId",
  protect,
  authorizeBusiness,
  authorizeModule("phone_repair"),
  authorizeRoles("owner", "manager", "employee"),
  updateRepairJob,
);

module.exports = router;
