const User = require("../models/User");
const Business = require("../models/Business");
const Payment = require("../models/Payment");
const { BusinessSubscription } = require("../models/Subscription");
const AuditLog = require("../models/AuditLog");

const getDashboardOverview = async (req, res) => {
  try {
    const { startDate, endDate, groupBy = "day" } = req.query;

    const dateFilter = {};
    if (startDate) dateFilter.$gte = new Date(startDate);
    if (endDate) dateFilter.$lte = new Date(endDate);
    const hasDateFilter = Object.keys(dateFilter).length > 0;

    const [
      totalUsers,
      activeUsers,
      suspendedUsers,
    ] = await Promise.all([
      User.countDocuments(),
      User.countDocuments({ status: "active" }),
      User.countDocuments({ status: "suspended" }),
    ]);

    const [
      totalBusinesses,
      activeBusinesses,
      suspendedBusinesses,
    ] = await Promise.all([
      Business.countDocuments(),
      Business.countDocuments({ status: "active" }),
      Business.countDocuments({ status: "suspended" }),
    ]);

    const [
      totalSubscriptions,
      activeSubscriptions,
      expiredSubscriptions,
    ] = await Promise.all([
      BusinessSubscription.countDocuments(),
      BusinessSubscription.countDocuments({ status: "active" }),
      BusinessSubscription.countDocuments({ status: "expired" }),
    ]);

    const [
      totalPayments,
      successfulPayments,
      pendingPayments,
      failedPayments,
      totalRevenue,
    ] = await Promise.all([
      Payment.countDocuments(),
      Payment.countDocuments({ status: "successful" }),
      Payment.countDocuments({ status: "pending" }),
      Payment.countDocuments({ status: "failed" }),
      Payment.aggregate([
        { $match: { status: "successful" } },
        { $group: { _id: null, total: { $sum: "$amount" } } },
      ]),
    ]);

    const recentUsers = await User.find({})
      .sort({ createdAt: -1 })
      .limit(10)
      .select("fullName email status createdAt");

    const recentBusinesses = await Business.find({})
      .sort({ createdAt: -1 })
      .limit(10)
      .populate("owner", "fullName email")
      .select("name businessType status createdAt owner");

    const recentActivity = await AuditLog.find({})
      .sort({ timestamp: -1 })
      .limit(20)
      .select("actorName action entityType entityName description timestamp");

    const revenueOverTime = await Payment.aggregate([
      {
        $match: {
          status: "successful",
          ...(hasDateFilter ? { transactionDate: dateFilter } : {}),
        },
      },
      {
        $group: {
          _id: { $dateToString: { format: "%Y-%m-%d", date: "$transactionDate" } },
          total: { $sum: "$amount" },
          count: { $sum: 1 },
        },
      },
      { $sort: { _id: 1 } },
    ]);

    const businessesByType = await Business.aggregate([
      { $group: { _id: "$businessType", count: { $sum: 1 } } },
    ]);

    return res.status(200).json({
      success: true,
      data: {
        kpis: {
          totalUsers,
          activeUsers,
          suspendedUsers,
          totalBusinesses,
          activeBusinesses,
          suspendedBusinesses,
          totalSubscriptions,
          activeSubscriptions,
          expiredSubscriptions,
          totalPayments,
          successfulPayments,
          pendingPayments,
          failedPayments,
          totalRevenue: totalRevenue[0]?.total || 0,
        },
        analytics: {
          businessesByType,
          revenueOverTime,
        },
        recentRegistrations: recentUsers,
        recentBusinesses,
        recentActivity,
      },
    });
  } catch (error) {
    console.error("Dashboard overview error:", error);
    return res.status(500).json({
      success: false,
      message: "Failed to retrieve dashboard overview",
    });
  }
};

module.exports = { getDashboardOverview };