const express = require("express");
const { protectAdmin } = require("../middleware/adminAuthMiddleware");
const { getBusinesses, getBusinessDetails, updateBusiness, deleteBusiness, suspendBusiness, reactivateBusiness } = require("../controllers/adminBusinessController");
const { updateRepairJobStatusAsAdmin } = require("../repair/controllers/repairController");

const router = express.Router();
router.get("/", protectAdmin, getBusinesses);
router.get("/:businessId", protectAdmin, getBusinessDetails);
router.patch(
  "/:businessId/repairs/:jobId/status",
  protectAdmin,
  updateRepairJobStatusAsAdmin,
);
router.patch("/:businessId", protectAdmin, updateBusiness);
router.delete("/:businessId", protectAdmin, deleteBusiness);
router.patch("/:businessId/suspend", protectAdmin, suspendBusiness);
router.patch("/:businessId/reactivate", protectAdmin, reactivateBusiness);
module.exports = router;
