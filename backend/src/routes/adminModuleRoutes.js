const express = require("express");
const { protectAdmin } = require("../middleware/adminAuthMiddleware");
const { getModules, getModuleUsage, toggleModule } = require("../controllers/adminModuleController");

const router = express.Router();
router.get("/", protectAdmin, getModules);
router.get("/usage", protectAdmin, getModuleUsage);
router.patch("/:moduleKey/toggle", protectAdmin, toggleModule);
module.exports = router;
