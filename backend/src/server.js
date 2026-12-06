// Load environment variables
require("dotenv").config();

const connectDatabase = require("./config/database");
const authRoutes = require("./routes/authRoutes");
const adminAuthRoutes = require("./routes/adminAuthRoutes");
const adminDashboardRoutes = require("./routes/adminDashboardRoutes");
const adminUserRoutes = require("./routes/adminUserRoutes");
const adminBusinessRoutes = require("./routes/adminBusinessRoutes");
const adminSubscriptionRoutes = require("./routes/adminSubscriptionRoutes");
const adminPaymentRoutes = require("./routes/adminPaymentRoutes");
const adminModuleRoutes = require("./routes/adminModuleRoutes");
const adminAuditRoutes = require("./routes/adminAuditRoutes");
const adminMonitoringRoutes = require("./routes/adminMonitoringRoutes");
const adminSettingsRoutes = require("./routes/adminSettingsRoutes");
const businessRoutes = require("./routes/businessRoutes");
const serviceRoutes = require("./routes/serviceRoutes");
const transactionRoutes = require("./routes/transactionRoutes");
const cyberRoutes = require("./cyber/routes/cyberRoutes");
const repairRoutes = require("./repair/routes/repairRoutes");
const inventoryRoutes = require("./routes/inventoryRoutes");
const stockMovementRoutes = require("./routes/stockMovementRoutes");
const productSaleRoutes = require("./routes/productSaleRoutes");
const expenseRoutes = require("./routes/expenseRoutes");
const dashboardRoutes = require("./routes/dashboardRoutes");
const mtushRoutes = require("./mtush/routes/mtushRoutes");
const dashboardSummaryRoutes = require("./routes/dashboardSummaryRoutes");
const cors = require("cors");


// Import Express
const express = require("express");

// Create Express application
const app = express();

// Middleware to read JSON request bodies
app.use(express.json());
app.use(cors());
app.use("/api/auth", authRoutes);
app.use("/api/admin", adminAuthRoutes);
app.use("/api/admin", adminDashboardRoutes);
app.use("/api/admin/users", adminUserRoutes);
app.use("/api/admin/businesses", adminBusinessRoutes);
app.use("/api/admin/subscriptions", adminSubscriptionRoutes);
app.use("/api/admin/payments", adminPaymentRoutes);
app.use("/api/admin/modules", adminModuleRoutes);
app.use("/api/admin/audit-logs", adminAuditRoutes);
app.use("/api/admin/monitoring", adminMonitoringRoutes);
app.use("/api/admin/settings", adminSettingsRoutes);
app.use("/api/businesses", businessRoutes);
app.use("/api/businesses", serviceRoutes);
app.use("/api/businesses", transactionRoutes);
app.use("/api/businesses", cyberRoutes);
app.use("/api/businesses", repairRoutes);
app.use("/api/businesses", inventoryRoutes);
app.use("/api/businesses", stockMovementRoutes);
app.use("/api/businesses", productSaleRoutes);
app.use("/api/businesses", expenseRoutes);
app.use("/api/businesses", dashboardRoutes);
app.use("/api/businesses", mtushRoutes);
app.use("/api/businesses", dashboardSummaryRoutes);


// Basic API welcome route
app.get("/", (req, res) => {
  res.status(200).json({
    success: true,
    message: "Business Manager API is running",
  });
});

// Health-check route
app.get("/api/health", (req, res) => {
  res.status(200).json({
    success: true,
    status: "healthy",
  });
});


// Start server after connecting to MongoDB
const PORT = process.env.PORT || 3000;

const startServer = async () => {
  await connectDatabase();

  app.listen(PORT, () => {
    console.log(`Business Manager API running on port ${PORT}`);
  });
};

startServer();