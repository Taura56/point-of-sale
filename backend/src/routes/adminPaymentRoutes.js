const express = require("express");
const { protectAdmin } = require("../middleware/adminAuthMiddleware");
const { getPayments, recordPayment } = require("../controllers/adminPaymentController");

const router = express.Router();
router.get("/", protectAdmin, getPayments);
router.post("/", protectAdmin, recordPayment);
module.exports = router;
