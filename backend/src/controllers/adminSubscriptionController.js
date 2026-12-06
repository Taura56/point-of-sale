const { SubscriptionPlan, BusinessSubscription } = require("../models/Subscription");
const Business = require("../models/Business");
const { logAdminAction } = require("../services/adminAuditService");

const getPlans = async (req, res) => {
  try {
    const plans = await SubscriptionPlan.find({}).sort({ billingDuration: 1, price: 1 });
    return res.status(200).json({ success: true, data: plans.map(p => ({ id: p._id, name: p.name, description: p.description, price: p.price, currency: p.currency, billingDuration: p.billingDuration, durationDays: p.durationDays, isActive: p.isActive, isTrial: p.isTrial, trialDays: p.trialDays, features: p.features, moduleAccess: p.moduleAccess })) });
  } catch (error) {
    console.error("Get plans error:", error);
    return res.status(500).json({ success: false, message: "Failed to retrieve subscription plans" });
  }
};

const createPlan = async (req, res) => {
  try {
    const { name, description, price, currency, billingDuration, durationDays, isTrial, trialDays, features, moduleAccess } = req.body || {};
    if (!name || !price || !billingDuration || !durationDays) {
      return res.status(400).json({ success: false, message: "Name, price, billing duration, and duration days are required" });
    }
    if (!["monthly", "quarterly", "yearly"].includes(billingDuration)) return res.status(400).json({ success: false, message: "Invalid billing duration" });
    const plan = new SubscriptionPlan({ name, description, price, currency: currency || "KES", billingDuration, durationDays, isTrial: isTrial || false, trialDays: trialDays || 0, features: features || [], moduleAccess: moduleAccess || [] });
    await plan.save();
    await logAdminAction({ actorId: req.admin._id, actorName: req.admin.fullName, action: "subscription.plan.create", entityType: "SubscriptionPlan", entityId: plan._id, entityName: plan.name, description: `Created subscription plan ${plan.name}`, ipAddress: req.ip });
    return res.status(201).json({ success: true, message: "Subscription plan created", data: { id: plan._id, name: plan.name, price: plan.price, billingDuration: plan.billingDuration } });
  } catch (error) {
    console.error("Create plan error:", error);
    return res.status(500).json({ success: false, message: "Failed to create subscription plan" });
  }
};

const getSubscriptions = async (req, res) => {
  try {
    const { page = 1, limit = 20, status, search } = req.query;
    const filter = {};
    if (status) filter.status = status;
    const subscriptions = await BusinessSubscription.find(filter).populate("business", "name businessType status").populate("plan", "name price billingDuration").sort({ createdAt: -1 }).skip((parseInt(page) - 1) * parseInt(limit)).limit(parseInt(limit));
    const total = await BusinessSubscription.countDocuments(filter);
    return res.status(200).json({ success: true, data: { subscriptions: subscriptions.map(s => ({ id: s._id, business: s.business ? { id: s.business._id, name: s.business.name, businessType: s.business.businessType } : null, plan: s.plan ? { id: s.plan._id, name: s.plan.name, price: s.plan.price, billingDuration: s.plan.billingDuration } : null, status: s.status, startDate: s.startDate, endDate: s.endDate, trialEndDate: s.trialEndDate, autoRenew: s.autoRenew, cancelledAt: s.cancelledAt, createdAt: s.createdAt })), pagination: { page: parseInt(page), limit: parseInt(limit), total, pages: Math.ceil(total / parseInt(limit)) } } });
  } catch (error) {
    console.error("Get subscriptions error:", error);
    return res.status(500).json({ success: false, message: "Failed to retrieve subscriptions" });
  }
};

const assignSubscription = async (req, res) => {
  try {
    const { businessId, planId, startDate, endDate } = req.body || {};
    if (!businessId || !planId || !endDate) return res.status(400).json({ success: false, message: "Business ID, plan ID, and end date are required" });
    const existing = await BusinessSubscription.findOne({ business: businessId });
    if (existing) return res.status(409).json({ success: false, message: "Business already has an active subscription" });
    const subscription = new BusinessSubscription({ business: businessId, plan: planId, status: "active", startDate: startDate || new Date(), endDate: new Date(endDate), createdBy: req.admin._id });
    await subscription.save();
    await logAdminAction({ actorId: req.admin._id, actorName: req.admin.fullName, action: "subscription.assign", entityType: "BusinessSubscription", entityId: subscription._id, entityName: businessId, description: `Assigned subscription to business ${businessId}`, ipAddress: req.ip });
    return res.status(201).json({ success: true, message: "Subscription assigned", data: { id: subscription._id, status: subscription.status, endDate: subscription.endDate } });
  } catch (error) {
    console.error("Assign subscription error:", error);
    return res.status(500).json({ success: false, message: "Failed to assign subscription" });
  }
};

const cancelSubscription = async (req, res) => {
  try {
    const { subscriptionId } = req.params;
    const subscription = await BusinessSubscription.findById(subscriptionId);
    if (!subscription) return res.status(404).json({ success: false, message: "Subscription not found" });
    if (subscription.status === "cancelled") return res.status(400).json({ success: false, message: "Subscription is already cancelled" });
    subscription.status = "cancelled";
    subscription.cancelledAt = new Date();
    await subscription.save();
    await logAdminAction({ actorId: req.admin._id, actorName: req.admin.fullName, action: "subscription.cancel", entityType: "BusinessSubscription", entityId: subscription._id, entityName: subscription.business.toString(), description: "Cancelled subscription", ipAddress: req.ip });
    return res.status(200).json({ success: true, message: "Subscription cancelled" });
  } catch (error) {
    console.error("Cancel subscription error:", error);
    return res.status(500).json({ success: false, message: "Failed to cancel subscription" });
  }
};

module.exports = { getPlans, createPlan, getSubscriptions, assignSubscription, cancelSubscription };
