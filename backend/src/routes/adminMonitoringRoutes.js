const express = require("express");
const { protectAdmin } = require("../middleware/adminAuthMiddleware");
const { getHealth, getStats } = require("../controllers/adminMonitoringController");

const router = express.Router();
router.get("/health", protectAdmin, getHealth);
router.get("/stats", protectAdmin, getStats);
module.exports = router;
