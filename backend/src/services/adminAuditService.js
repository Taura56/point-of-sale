const AuditLog = require("../models/AuditLog");

const logAdminAction = async ({
  actorId,
  actorName,
  action,
  entityType,
  entityId,
  entityName,
  description,
  metadata = {},
  ipAddress,
}) => {
  return AuditLog.create({
    actorType: "admin",
    actorId,
    actorName,
    action,
    entityType,
    entityId,
    entityName,
    description,
    metadata,
    ipAddress,
    timestamp: new Date(),
  });
};

module.exports = { logAdminAction };