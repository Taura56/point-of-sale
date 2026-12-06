const {
  BUSINESS_MODULE_KEYS,
  getEnabledBusinessModules,
} = require("../constants/businessModules");

// Reusable module authorization middleware.
// Accepts a single module key or an array of module keys.
// Verifies that at least one of the requested modules is active for the business.
// Returns 403 Forbidden when none of the requested modules are enabled.
const authorizeModule = (moduleKeys) => {
  const keys = Array.isArray(moduleKeys) ? moduleKeys : [moduleKeys];

  keys.forEach((key) => {
    if (typeof key !== "string" || !BUSINESS_MODULE_KEYS.includes(key)) {
      throw new Error(`Invalid module key: ${key}`);
    }
  });

  return (req, res, next) => {
    try {
      if (!req.business) {
        return res.status(500).json({
          success: false,
          message: "Business context not found",
        });
      }

      const enabledModules = getEnabledBusinessModules(req.business);

      const hasAccess = keys.some((key) => enabledModules.includes(key));

      if (!hasAccess) {
        return res.status(403).json({
          success: false,
          message:
            "This module is not enabled for your business. Please enable it in Settings.",
        });
      }

      next();
    } catch (error) {
      console.error("Module authorization error:", error.message);
      return res.status(500).json({
        success: false,
        message: "Module authorization failed",
      });
    }
  };
};

module.exports = { authorizeModule };
