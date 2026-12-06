const mongoose = require("mongoose");
const User = require("../models/User");
const Business = require("../models/Business");
const Payment = require("../models/Payment");
const { BusinessSubscription } = require("../models/Subscription");

const getHealth = async (req, res) => {
  try {
    const dbState = mongoose.connection.readyState;
    const dbStatus = dbState === 1 ? "connected" : dbState === 2 ? "connecting" : dbState === 3 ? "disconnecting" : "disconnected";
    const uptime = process.uptime();
    const memory = process.memoryUsage();
    const health = {
      status: dbStatus === "connected" ? "healthy" : "degraded",
      database: { status: dbStatus, connected: dbState === 1 },
      backend: { status: "running", uptime, environment: process.env.NODE_ENV || "development" },
      memory: { rss: Math.round(memory.rss / 1024 / 1024), heapUsed: Math.round(memory.heapUsed / 1024 / 1024), heapTotal: Math.round(memory.heapTotal / 1024 / 1024) },
      timestamp: new Date().toISOString(),
    };
    return res.status(200).json({ success: true, data: health });
  } catch (error) {
    console.error("Health check error:", error);
    return res.status(500).json({ success: false, message: "Health check failed" });
  }
};

const getStats = async (req, res) => {
  try {
    const [userCount, businessCount, paymentCount, subscriptionCount] = await Promise.all([
      User.countDocuments(), Business.countDocuments(), Payment.countDocuments(), BusinessSubscription.countDocuments(),
    ]);
    return res.status(200).json({ success: true, data: { users: userCount, businesses: businessCount, payments: paymentCount, subscriptions: subscriptionCount } });
  } catch (error) {
    console.error("Monitoring stats error:", error);
    return res.status(500).json({ success: false, message: "Failed to retrieve monitoring stats" });
  }
};

module.exports = { getHealth, getStats };
