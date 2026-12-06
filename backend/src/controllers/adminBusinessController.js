const mongoose = require("mongoose");
const Business = require("../models/Business");
const User = require("../models/User");
const {
  IMPLEMENTED_BUSINESS_MODULE_KEYS,
  getEnabledBusinessModules,
} = require("../constants/businessModules");
const Expense = require("../models/Expense");
const InventoryItem = require("../models/InventoryItem");
const MtushInstallmentOrder = require("../models/MtushInstallmentOrder");
const MtushPurchase = require("../models/MtushPurchase");
const Payment = require("../models/Payment");
const ProductSale = require("../models/ProductSale");
const RepairJob = require("../models/RepairJob");
const Service = require("../models/Service");
const ServiceEntry = require("../models/ServiceEntry");
const StockMovement = require("../models/StockMovement");
const Transaction = require("../models/Transaction");
const { BusinessSubscription } = require("../models/Subscription");
const { logAdminAction } = require("../services/adminAuditService");

const businessDataModels = [
  Expense,
  InventoryItem,
  MtushInstallmentOrder,
  MtushPurchase,
  Payment,
  ProductSale,
  RepairJob,
  Service,
  ServiceEntry,
  StockMovement,
  Transaction,
  BusinessSubscription,
];

const getBusinesses = async (req, res) => {
  try {
    const { page = 1, limit = 20, search, businessType, status, sortBy = "createdAt", sortOrder = "desc" } = req.query;
    const filter = {};
    if (status && ["active", "suspended"].includes(status)) filter.status = status;
    if (businessType) filter.businessType = businessType;
    if (search) {
      filter.$or = [
        { name: { $regex: search, $options: "i" } },
        { email: { $regex: search, $options: "i" } },
      ];
    }
    const sort = {}; sort[sortBy] = sortOrder === "asc" ? 1 : -1;
    const skip = (parseInt(page) - 1) * parseInt(limit);
    const [businesses, total] = await Promise.all([
      Business.find(filter).sort(sort).skip(skip).limit(parseInt(limit)).populate("owner", "fullName email"),
      Business.countDocuments(filter),
    ]);
    return res.status(200).json({
      success: true,
      data: {
        businesses: businesses.map(b => ({ id: b._id, name: b.name, businessType: b.businessType, status: b.status, phone: b.phone, email: b.email, location: b.location, enabledModules: b.enabledModules, createdAt: b.createdAt, owner: b.owner ? { id: b.owner._id, fullName: b.owner.fullName, email: b.owner.email } : null })),
        pagination: { page: parseInt(page), limit: parseInt(limit), total, pages: Math.ceil(total / parseInt(limit)) },
      },
    });
  } catch (error) {
    console.error("Get businesses error:", error);
    return res.status(500).json({ success: false, message: "Failed to retrieve businesses" });
  }
};

const getBusinessDetails = async (req, res) => {
  try {
    const { businessId } = req.params;
    if (!mongoose.Types.ObjectId.isValid(businessId)) {
      return res.status(400).json({ success: false, message: "Invalid business ID" });
    }
    const business = await Business.findById(businessId).populate("owner", "fullName email phone");
    if (!business) return res.status(404).json({ success: false, message: "Business not found" });
    const members = await User.find({ "memberships.business": businessId }).select("fullName email phone memberships status");
    const memberList = members.map(m => {
      const membership = m.memberships.find(mem => mem.business.toString() === businessId);
      return { id: m._id, fullName: m.fullName, email: m.email, phone: m.phone, role: membership ? membership.role : "unknown", status: membership ? membership.status : "unknown" };
    });
    return res.status(200).json({ success: true, data: { id: business._id, name: business.name, businessType: business.businessType, status: business.status, phone: business.phone, email: business.email, location: business.location, enabledModules: business.enabledModules, createdAt: business.createdAt, owner: business.owner ? { id: business.owner._id, fullName: business.owner.fullName, email: business.owner.email, phone: business.owner.phone } : null, members: memberList } });
  } catch (error) {
    console.error("Get business details error:", error);
    return res.status(500).json({ success: false, message: "Failed to retrieve business details" });
  }
};

const updateBusiness = async (req, res) => {
  const { businessId } = req.params;
  const { name, businessType, phone, email, location, enabledModules } =
    req.body || {};
  if (!mongoose.Types.ObjectId.isValid(businessId)) {
    return res.status(400).json({ success: false, message: "Invalid business ID" });
  }
  if (name !== undefined && (typeof name !== "string" || !name.trim())) {
    return res.status(400).json({ success: false, message: "Business name cannot be empty" });
  }
  if (email !== undefined && typeof email !== "string") {
    return res.status(400).json({ success: false, message: "Invalid business email" });
  }
  if (email && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email.trim())) {
    return res.status(400).json({ success: false, message: "Enter a valid business email" });
  }
  if (["phone", "location"].some((key) => req.body?.[key] !== undefined && typeof req.body[key] !== "string")) {
    return res.status(400).json({ success: false, message: "Invalid business contact information" });
  }
  if (
    businessType !== undefined &&
    !Business.schema.path("businessType").enumValues.includes(businessType)
  ) {
    return res.status(400).json({ success: false, message: "Invalid business type" });
  }
  if (
    enabledModules !== undefined &&
    (!Array.isArray(enabledModules) ||
      enabledModules.some(
        (module) =>
          typeof module !== "string" ||
          !IMPLEMENTED_BUSINESS_MODULE_KEYS.includes(module),
      ))
  ) {
    return res.status(400).json({
      success: false,
      message: "Choose valid implemented business modules",
    });
  }
  if (
    enabledModules !== undefined &&
    new Set(enabledModules).size < 2
  ) {
    return res.status(400).json({
      success: false,
      message: "Mixed businesses require at least two enabled modules",
    });
  }

  try {
    const business = await Business.findById(businessId);
    if (!business) {
      return res.status(404).json({ success: false, message: "Business not found" });
    }
    if (
      enabledModules !== undefined &&
      (businessType ?? business.businessType) !== "mixed"
    ) {
      return res.status(400).json({
        success: false,
        message: "Enabled modules can only be set for Mixed businesses",
      });
    }

    if (name !== undefined) business.name = name.trim();
    if (businessType !== undefined && businessType !== business.businessType) {
      const previousType = business.businessType;
      business.businessType = businessType;
      if (businessType === "mixed") {
        business.enabledModules =
          enabledModules ||
          (previousType === "mixed"
            ? business.enabledModules
            : ["cybercafe", "phone_repair"]);
      } else {
        business.enabledModules = businessType === "other" ? [] : [businessType];
      }
    } else if (business.businessType === "mixed" && enabledModules !== undefined) {
      business.enabledModules = [...new Set(enabledModules)];
    }
    if (phone !== undefined) business.phone = phone.trim();
    if (email !== undefined) business.email = email.trim().toLowerCase();
    if (location !== undefined) business.location = location.trim();
    await business.save();

    await logAdminAction({
      actorId: req.admin._id,
      actorName: req.admin.fullName,
      action: "business.update",
      entityType: "Business",
      entityId: business._id,
      entityName: business.name,
      description: `Updated business ${business.name}`,
      metadata: { updatedFields: Object.keys(req.body || {}) },
      ipAddress: req.ip,
    });

    return res.status(200).json({
      success: true,
      message: "Business updated successfully",
      data: {
        id: business._id,
        name: business.name,
        businessType: business.businessType,
        enabledModules: getEnabledBusinessModules(business),
        status: business.status,
        phone: business.phone,
        email: business.email,
        location: business.location,
      },
    });
  } catch (error) {
    console.error("Update business error:", error);
    return res.status(500).json({ success: false, message: "Failed to update business" });
  }
};

const deleteBusiness = async (req, res) => {
  const { businessId } = req.params;
  if (!mongoose.Types.ObjectId.isValid(businessId)) {
    return res.status(400).json({ success: false, message: "Invalid business ID" });
  }
  if (req.body?.confirm !== true) {
    return res.status(400).json({ success: false, message: "Confirmation required to delete a business" });
  }

  const session = await mongoose.startSession();
  try {
    let deletedBusiness;
    await session.withTransaction(async () => {
      const business = await Business.findById(businessId).session(session);
      if (!business) {
        const error = new Error("Business not found");
        error.statusCode = 404;
        throw error;
      }

      const [memberCount, ...relatedCounts] = await Promise.all([
        User.countDocuments({ "memberships.business": businessId }).session(session),
        ...businessDataModels.map((Model) =>
          Model.countDocuments({ business: businessId }).session(session),
        ),
      ]);
      if (memberCount > 0 || relatedCounts.some((count) => count > 0)) {
        const error = new Error("Businesses with users or operational records cannot be deleted. Suspend the business instead.");
        error.statusCode = 409;
        throw error;
      }

      deletedBusiness = {
        id: business._id,
        name: business.name,
      };
      await User.updateMany(
        {},
        { $pull: { dashboardDisplayPreferences: { business: businessId } } },
        { session },
      );
      await Business.deleteOne({ _id: businessId }, { session });
    });

    await logAdminAction({
      actorId: req.admin._id,
      actorName: req.admin.fullName,
      action: "business.delete",
      entityType: "Business",
      entityId: deletedBusiness.id,
      entityName: deletedBusiness.name,
      description: `Deleted empty business ${deletedBusiness.name}`,
      ipAddress: req.ip,
    });

    return res.status(200).json({ success: true, message: "Business deleted successfully" });
  } catch (error) {
    console.error("Delete business error:", error);
    return res.status(error.statusCode || 500).json({
      success: false,
      message: error.message || "Failed to delete business",
    });
  } finally {
    await session.endSession();
  }
};

const suspendBusiness = async (req, res) => {
  try {
    const { businessId } = req.params;
    const { reason } = req.body || {};
    if (!require("mongoose").Types.ObjectId.isValid(businessId)) return res.status(400).json({ success: false, message: "Invalid business ID" });
    const business = await Business.findById(businessId);
    if (!business) return res.status(404).json({ success: false, message: "Business not found" });
    if (business.status === "suspended") return res.status(400).json({ success: false, message: "Business is already suspended" });
    business.status = "suspended";
    await business.save();
    await logAdminAction({ actorId: req.admin._id, actorName: req.admin.fullName, action: "business.suspend", entityType: "Business", entityId: business._id, entityName: business.name, description: `Suspended business ${business.name}${reason ? ": " + reason : ""}`, metadata: { reason }, ipAddress: req.ip });
    return res.status(200).json({ success: true, message: "Business suspended successfully", data: { id: business._id, name: business.name, status: business.status } });
  } catch (error) {
    console.error("Suspend business error:", error);
    return res.status(500).json({ success: false, message: "Failed to suspend business" });
  }
};

const reactivateBusiness = async (req, res) => {
  try {
    const { businessId } = req.params;
    if (!require("mongoose").Types.ObjectId.isValid(businessId)) return res.status(400).json({ success: false, message: "Invalid business ID" });
    const business = await Business.findById(businessId);
    if (!business) return res.status(404).json({ success: false, message: "Business not found" });
    if (business.status === "active") return res.status(400).json({ success: false, message: "Business is already active" });
    business.status = "active";
    await business.save();
    await logAdminAction({ actorId: req.admin._id, actorName: req.admin.fullName, action: "business.reactivate", entityType: "Business", entityId: business._id, entityName: business.name, description: `Reactivated business ${business.name}`, ipAddress: req.ip });
    return res.status(200).json({ success: true, message: "Business reactivated successfully", data: { id: business._id, name: business.name, status: business.status } });
  } catch (error) {
    console.error("Reactivate business error:", error);
    return res.status(500).json({ success: false, message: "Failed to reactivate business" });
  }
};

module.exports = { getBusinesses, getBusinessDetails, updateBusiness, deleteBusiness, suspendBusiness, reactivateBusiness };
