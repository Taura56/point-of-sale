const { getEnabledBusinessModules } = require("../../constants/businessModules");

// Allow Mtush access for:
// - Standalone Mtush accounts (businessType === "mtush")
// - Mixed Business accounts with an active Mtush operational business
const requireMtushBusiness = (req, res, next) => {
  try {
    if (!req.business) {
      return res.status(500).json({
        success: false,
        message: "Business context not found",
      });
    }

    const enabledModules = getEnabledBusinessModules(req.business);

    const isMtushStandalone = req.business.businessType === "mtush";
    const isMtushModuleActive = enabledModules.includes("mtush");

    if (isMtushStandalone || isMtushModuleActive) {
      return next();
    }

    return res.status(403).json({
      success: false,
      message: "This endpoint is only available to Mtush businesses.",
    });
  } catch (error) {
    console.error("Mtush authorization error:", error.message);
    return res.status(500).json({
      success: false,
      message: "Mtush authorization failed",
    });
  }
};

module.exports = { requireMtushBusiness };