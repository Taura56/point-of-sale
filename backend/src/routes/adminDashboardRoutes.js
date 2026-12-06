const express = require("express");
const { protectAdmin } = require("../middleware/adminAuthMiddleware");
const { getDashboardOverview } = require("../controllers/adminDashboardController");

const router = express.Router();
router.get("/dashboard/overview", protectAdmin, getDashboardOverview);
module.exports = router;
