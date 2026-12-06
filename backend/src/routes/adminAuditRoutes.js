const express = require("express");
const { protectAdmin } = require("../middleware/adminAuthMiddleware");
const { getAuditLogs } = require("../controllers/adminAuditController");

const router = express.Router();
router.get("/", protectAdmin, getAuditLogs);
module.exports = router;
