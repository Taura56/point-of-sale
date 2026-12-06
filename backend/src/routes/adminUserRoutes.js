const express = require("express");
const { protectAdmin } = require("../middleware/adminAuthMiddleware");
const { getUsers, getUserDetails, createUser, updateUser, updateUserRole, suspendUser, reactivateUser, resetUserPassword, deleteUser } = require("../controllers/adminUserController");

const router = express.Router();
router.get("/", protectAdmin, getUsers);
router.get("/:userId", protectAdmin, getUserDetails);
router.post("/", protectAdmin, createUser);
router.patch("/:userId", protectAdmin, updateUser);
router.patch("/:userId/role", protectAdmin, updateUserRole);
router.patch("/:userId/suspend", protectAdmin, suspendUser);
router.patch("/:userId/reactivate", protectAdmin, reactivateUser);
router.post("/:userId/reset-password", protectAdmin, resetUserPassword);
router.delete("/:userId", protectAdmin, deleteUser);
module.exports = router;
