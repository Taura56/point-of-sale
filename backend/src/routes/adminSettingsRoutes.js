const express = require("express");
const { protectAdmin } = require("../middleware/adminAuthMiddleware");
const { getSettings, updateSetting } = require("../controllers/adminSettingsController");

const router = express.Router();
router.get("/", protectAdmin, getSettings);
router.patch("/:key", protectAdmin, updateSetting);
module.exports = router;
