const PlatformSettings = require("../models/PlatformSettings");
const { logAdminAction } = require("../services/adminAuditService");

const getSettings = async (req, res) => {
  try {
    const settings = await PlatformSettings.find({}).sort({ category: 1, key: 1 });
    const result = {};
    settings.forEach(s => { result[s.key] = { value: s.value, type: s.type, category: s.category, isPublic: s.isPublic, description: s.description }; });
    return res.status(200).json({ success: true, data: result });
  } catch (error) {
    console.error("Get settings error:", error);
    return res.status(500).json({ success: false, message: "Failed to retrieve settings" });
  }
};

const updateSetting = async (req, res) => {
  try {
    const { key } = req.params;
    const { value, type, category, description } = req.body || {};
    if (value === undefined) return res.status(400).json({ success: false, message: "Value is required" });
    const setting = await PlatformSettings.findOneAndUpdate(
      { key },
      { $set: { value, type: type || "string", category: category || "general", description, updatedBy: req.admin._id } },
      { upsert: true, new: true }
    );
    await logAdminAction({ actorId: req.admin._id, actorName: req.admin.fullName, action: "setting.update", entityType: "PlatformSettings", entityId: setting._id, entityName: key, description: `Updated platform setting ${key}`, ipAddress: req.ip });
    return res.status(200).json({ success: true, message: "Setting updated", data: { key: setting.key, value: setting.value } });
  } catch (error) {
    console.error("Update setting error:", error);
    return res.status(500).json({ success: false, message: "Failed to update setting" });
  }
};

module.exports = { getSettings, updateSetting };
