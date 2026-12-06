const Payment = require("../models/Payment");
const Business = require("../models/Business");
const User = require("../models/User");
const { logAdminAction } = require("../services/adminAuditService");

const getPayments = async (req, res) => {
  try {
    const { page = 1, limit = 20, status, search, startDate, endDate } = req.query;
    const filter = {};
    if (status) filter.status = status;
    if (startDate || endDate) { filter.transactionDate = {}; if (startDate) filter.transactionDate.$gte = new Date(startDate); if (endDate) filter.transactionDate.$lte = new Date(endDate); }
    if (search) {
      const business = await Business.findOne({ name: { $regex: search, $options: "i" } });
      filter.$or = [
        { reference: { $regex: search, $options: "i" } },
        business ? { business: business._id } : { business: null },
      ];
    }
    const payments = await Payment.find(filter).populate("business", "name businessType").populate("user", "fullName email").sort({ transactionDate: -1 }).skip((parseInt(page) - 1) * parseInt(limit)).limit(parseInt(limit));
    const total = await Payment.countDocuments(filter);
    return res.status(200).json({ success: true, data: { payments: payments.map(p => ({ id: p._id, reference: p.reference, business: p.business ? { id: p.business._id, name: p.business.name } : null, user: p.user ? { id: p.user._id, fullName: p.user.fullName, email: p.user.email } : null, amount: p.amount, currency: p.currency, paymentMethod: p.paymentMethod, status: p.status, transactionDate: p.transactionDate, description: p.description })), pagination: { page: parseInt(page), limit: parseInt(limit), total, pages: Math.ceil(total / parseInt(limit)) } } });
  } catch (error) {
    console.error("Get payments error:", error);
    return res.status(500).json({ success: false, message: "Failed to retrieve payments" });
  }
};

const recordPayment = async (req, res) => {
  try {
    const { reference, businessId, userId, amount, currency, paymentMethod, status, description } = req.body || {};
    if (!reference || !businessId || !userId || !amount || !paymentMethod) return res.status(400).json({ success: false, message: "Reference, business, user, amount, and payment method are required" });
    const existing = await Payment.findOne({ reference });
    if (existing) return res.status(409).json({ success: false, message: "Payment reference already exists" });
    const payment = new Payment({ reference, business: businessId, user: userId, amount, currency: currency || "KES", paymentMethod, status: status || "pending", description, recordedBy: req.admin._id });
    await payment.save();
    await logAdminAction({ actorId: req.admin._id, actorName: req.admin.fullName, action: "payment.record", entityType: "Payment", entityId: payment._id, entityName: reference, description: `Recorded payment ${reference} of ${amount} ${currency}`, ipAddress: req.ip });
    return res.status(201).json({ success: true, message: "Payment recorded", data: { id: payment._id, reference: payment.reference, amount: payment.amount, status: payment.status } });
  } catch (error) {
    console.error("Record payment error:", error);
    if (error.code === 11000) return res.status(409).json({ success: false, message: "Payment reference already exists" });
    return res.status(500).json({ success: false, message: "Failed to record payment" });
  }
};

module.exports = { getPayments, recordPayment };
