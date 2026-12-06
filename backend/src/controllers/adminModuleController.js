const PlatformModule = require("../models/PlatformModule");
const Business = require("../models/Business");
const BUSINESS_MODULES = require("../constants/businessModules").BUSINESS_MODULES;
const { logAdminAction } = require("../services/adminAuditService");

const getModules = async (req, res) => {
  try {
    const modules = await PlatformModule.find({}).sort({ key: 1 });
    if (modules.length === 0) {
      const seed = BUSINESS_MODULES.map(m => ({ key: m.key, name: m.name, description: m.description, isAvailable: true, category: "optional" }));
      await PlatformModule.insertMany(seed);
      return res.status(200).json({ success: true, data: seed.map(m => ({ key: m.key, name: m.name, description: m.description, isAvailable: m.isAvailable })) });
    }
    return res.status(200).json({ success: true, data: modules.map(m => ({ key: m.key, name: m.name, description: m.description, isAvailable: m.isAvailable, category: m.category })) });
  } catch (error) {
    console.error("Get modules error:", error);
    return res.status(500).json({ success: false, message: "Failed to retrieve modules" });
  }
};

const getModuleUsage = async (req, res) => {
  try {
    const modules = await PlatformModule.find({}).sort({ key: 1 });
    const usage = await Promise.all(modules.map(async (m) => {
      const count = await Business.countDocuments({ enabledModules: m.key });
      return { key: m.key, name: m.name, isAvailable: m.isAvailable, businessCount: count };
    }));
    return res.status(200).json({ success: true, data: usage });
  } catch (error) {
    console.error("Get module usage error:", error);
    return res.status(500).json({ success: false, message: "Failed to retrieve module usage" });
  }
};

const toggleModule = async (req, res) => {
  try {
    const { moduleKey } = req.params;
    const { isAvailable } = req.body || {};
    const module = await PlatformModule.findOne({ key: moduleKey });
    if (!module) return res.status(404).json({ success: false, message: "Module not found" });
    module.isAvailable = isAvailable !== undefined ? isAvailable : !module.isAvailable;
    module.updatedBy = req.admin._id;
    await module.save();
    await logAdminAction({ actorId: req.admin._id, actorName: req.admin.fullName, action: "module.toggle", entityType: "PlatformModule", entityId: module._id, entityName: module.name, description: `Module ${module.name} ${module.isAvailable ? "enabled" : "disabled"}`, ipAddress: req.ip });
    return res.status(200).json({ success: true, message: `Module ${module.isAvailable ? "enabled" : "disabled"}`, data: { key: module.key, isAvailable: module.isAvailable } });
  } catch (error) {
    console.error("Toggle module error:", error);
    return res.status(500).json({ success: false, message: "Failed to toggle module" });
  }
};

module.exports = { getModules, getModuleUsage, toggleModule };
