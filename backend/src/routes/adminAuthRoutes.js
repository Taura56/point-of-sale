
const express = require("express");

const {
  login,
  getMe,
  logout,
} = require("../controllers/adminAuthController");

const {
  protectAdmin,
} = require("../middleware/adminAuthMiddleware");

const router = express.Router();

// Admin login
router.post("/login", login);

// Verify logged-in administrator
router.get("/me", protectAdmin, getMe);
router.post("/logout", protectAdmin, logout);

module.exports = router;
