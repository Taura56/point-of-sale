const express = require("express");
const { protectAdmin } = require("../middleware/adminAuthMiddleware");
const { getPlans, createPlan, getSubscriptions, assignSubscription, cancelSubscription } = require("../controllers/adminSubscriptionController");

const router = express.Router();
router.get("/plans", protectAdmin, getPlans);
router.post("/plans", protectAdmin, createPlan);
router.get("/", protectAdmin, getSubscriptions);
router.post("/assign", protectAdmin, assignSubscription);
router.patch("/:subscriptionId/cancel", protectAdmin, cancelSubscription);
module.exports = router;
