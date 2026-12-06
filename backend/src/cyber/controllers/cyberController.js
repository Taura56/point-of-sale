const { getCyberMetrics } = require("../services/cyberReportingService");
const { getEnabledBusinessModules } = require("../../constants/businessModules");

const CYBER_DISPLAY_KEYS = [
  "cyberDailyIncome",
  "cyberWeeklyTithe",
  "cyberDailyExpenses",
  "cyberDailyProfit",
  "cyberDailyTransactions",
  "cyberWeeklyGraph",
];

const DEFAULT_CYBER_DISPLAYS = [...CYBER_DISPLAY_KEYS];
const MAX_REPORT_RANGE_MS = 32 * 24 * 60 * 60 * 1000;

const requireCyberBusiness = (req, res) => {
  if (getEnabledBusinessModules(req.business).includes("cybercafe")) return true;
  res.status(403).json({
    success: false,
    message: "Cyber services are not enabled for this business",
  });
  return false;
};

const parseDateRange = (query) => {
  if (typeof query.startDate !== "string" || typeof query.endDate !== "string") {
    return null;
  }

  const startDate = new Date(query.startDate);
  const endDate = new Date(query.endDate);
  const range = endDate.getTime() - startDate.getTime();
  if (
    !Number.isFinite(startDate.getTime()) ||
    !Number.isFinite(endDate.getTime()) ||
    range <= 0 ||
    range > MAX_REPORT_RANGE_MS
  ) {
    return null;
  }

  return { startDate, endDate };
};

const getCyberDashboard = async (req, res) => {
  if (!requireCyberBusiness(req, res)) return;
  const range = parseDateRange(req.query);
  if (!range) {
    return res.status(400).json({
      success: false,
      message: "A valid Cyber dashboard date range is required",
    });
  }

  try {
    const data = await getCyberMetrics(
      req.business._id,
      range.startDate,
      range.endDate,
      {
        moduleKey: "cybercafe",
        isMixed: req.business.businessType === "mixed",
      },
    );
    return res.status(200).json({ success: true, data });
  } catch (error) {
    console.error("Get Cyber dashboard error:", error);
    return res.status(500).json({
      success: false,
      message: "Failed to retrieve Cyber dashboard data",
    });
  }
};

const getCyberReports = async (req, res) => {
  if (!requireCyberBusiness(req, res)) return;
  const range = parseDateRange(req.query);
  if (!range) {
    return res.status(400).json({
      success: false,
      message: "A valid Cyber report date range is required",
    });
  }

  try {
    const data = await getCyberMetrics(
      req.business._id,
      range.startDate,
      range.endDate,
      {
        moduleKey: "cybercafe",
        isMixed: req.business.businessType === "mixed",
      },
    );
    return res.status(200).json({ success: true, data });
  } catch (error) {
    console.error("Get Cyber reports error:", error);
    return res.status(500).json({
      success: false,
      message: "Failed to retrieve Cyber report data",
    });
  }
};

const getCyberDashboardDisplays = (req, res) => {
  if (!requireCyberBusiness(req, res)) return;
  const preference = req.user.dashboardDisplayPreferences?.find(
    (entry) => entry.business.toString() === req.business._id.toString(),
  );
  const savedDisplays = preference
    ? preference.displays.filter((display) => CYBER_DISPLAY_KEYS.includes(display))
    : [];
  const displays =
    !preference || (preference.displays.length > 0 && savedDisplays.length === 0)
      ? DEFAULT_CYBER_DISPLAYS
      : savedDisplays;

  return res.status(200).json({
    success: true,
    data: { displays },
  });
};

const updateCyberDashboardDisplays = async (req, res) => {
  if (!requireCyberBusiness(req, res)) return;
  const { displays } = req.body || {};
  if (
    !Array.isArray(displays) ||
    displays.some(
      (display) =>
        typeof display !== "string" || !CYBER_DISPLAY_KEYS.includes(display),
    )
  ) {
    return res.status(400).json({
      success: false,
      message: "Choose valid Cyber dashboard displays",
    });
  }

  const uniqueDisplays = [...new Set(displays)];
  if (!req.user.dashboardDisplayPreferences) {
    req.user.dashboardDisplayPreferences = [];
  }
  const preference = req.user.dashboardDisplayPreferences.find(
    (entry) => entry.business.toString() === req.business._id.toString(),
  );

  if (preference) {
    preference.displays = uniqueDisplays;
  } else {
    req.user.dashboardDisplayPreferences.push({
      business: req.business._id,
      displays: uniqueDisplays,
    });
  }

  try {
    await req.user.save();
    return res.status(200).json({
      success: true,
      message: "Cyber dashboard displays updated successfully",
      data: { displays: uniqueDisplays },
    });
  } catch (error) {
    console.error("Update Cyber dashboard displays error:", error);
    return res.status(500).json({
      success: false,
      message: "Failed to update Cyber dashboard displays",
    });
  }
};

module.exports = {
  getCyberDashboard,
  getCyberDashboardDisplays,
  getCyberReports,
  updateCyberDashboardDisplays,
};
