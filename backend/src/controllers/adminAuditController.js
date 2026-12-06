const AuditLog = require("../models/AuditLog");

const getAuditLogs = async (req, res) => {
  try {
    const { page = 1, limit = 20, action, entityType, startDate, endDate, search } = req.query;
    const filter = {};
    if (action) filter.action = action;
    if (entityType) filter.entityType = entityType;
    if (startDate || endDate) { filter.timestamp = {}; if (startDate) filter.timestamp.$gte = new Date(startDate); if (endDate) filter.timestamp.$lte = new Date(endDate); }
    if (search) { filter.$or = [ { actorName: { $regex: search, $options: "i" } }, { description: { $regex: search, $options: "i" } }, { entityName: { $regex: search, $options: "i" } } ]; }
    const logs = await AuditLog.find(filter).sort({ timestamp: -1 }).skip((parseInt(page) - 1) * parseInt(limit)).limit(parseInt(limit));
    const total = await AuditLog.countDocuments(filter);
    return res.status(200).json({ success: true, data: { logs: logs.map(l => ({ id: l._id, actorType: l.actorType, actorId: l.actorId, actorName: l.actorName, action: l.action, entityType: l.entityType, entityId: l.entityId, entityName: l.entityName, description: l.description, metadata: l.metadata, ipAddress: l.ipAddress, timestamp: l.timestamp })), pagination: { page: parseInt(page), limit: parseInt(limit), total, pages: Math.ceil(total / parseInt(limit)) } } });
  } catch (error) {
    console.error("Get audit logs error:", error);
    return res.status(500).json({ success: false, message: "Failed to retrieve audit logs" });
  }
};

module.exports = { getAuditLogs };
