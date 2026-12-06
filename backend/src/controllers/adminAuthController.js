
const jwt = require("jsonwebtoken");
const Admin = require("../models/Admin");
const { logAdminAction } = require("../services/adminAuditService");

// POST /api/admin/login
const login = async (req, res) => {
  try {
    const { email, password } = req.body;

    if (!email || !password) {
      return res.status(400).json({
        success: false,
        message: "Email and password are required.",
      });
    }

    if (!process.env.ADMIN_JWT_SECRET) {
      console.error("ADMIN_JWT_SECRET is not configured.");

      return res.status(500).json({
        success: false,
        message: "Admin authentication is not configured.",
      });
    }

    const admin = await Admin.findOne({
      email: email.trim().toLowerCase(),
    }).select("+password");

    if (!admin || !(await admin.comparePassword(password))) {
      return res.status(401).json({
        success: false,
        message: "Invalid email or password.",
      });
    }

    if (admin.status !== "active") {
      return res.status(403).json({
        success: false,
        message: "This administrator account is suspended.",
      });
    }

    await logAdminAction({
      actorId: admin._id,
      actorName: admin.fullName,
      action: "admin.login",
      entityType: "Admin",
      entityId: admin._id,
      entityName: admin.fullName,
      description: `Administrator ${admin.email} logged in`,
      ipAddress: req.ip,
    });

    const token = jwt.sign(
      {
        adminId: admin._id.toString(),
        tokenType: "admin",
        sessionVersion: admin.tokenVersion,
      },
      process.env.ADMIN_JWT_SECRET,
      {
        expiresIn: process.env.ADMIN_JWT_EXPIRES_IN || "8h",
      }
    );

    return res.status(200).json({
      success: true,
      message: "Admin login successful.",
      token,
      admin: {
        id: admin._id,
        fullName: admin.fullName,
        email: admin.email,
        status: admin.status,
      },
    });
  } catch (error) {
    console.error("Admin login error:", error);

    return res.status(500).json({
      success: false,
      message: "Unable to log in to the admin portal.",
    });
  }
};

// GET /api/admin/me
const getMe = async (req, res) => {
  return res.status(200).json({
    success: true,
    admin: {
      id: req.admin._id,
      fullName: req.admin.fullName,
      email: req.admin.email,
      status: req.admin.status,
    },
  });
};

const logout = async (req, res) => {
  try {
    req.admin.tokenVersion += 1;
    await req.admin.save();

    await logAdminAction({
      actorId: req.admin._id,
      actorName: req.admin.fullName,
      action: "admin.logout",
      entityType: "Admin",
      entityId: req.admin._id,
      entityName: req.admin.fullName,
      description: `Administrator ${req.admin.email} logged out`,
      ipAddress: req.ip,
    });

    return res.status(200).json({
      success: true,
      message: "Admin logout recorded.",
    });
  } catch (error) {
    console.error("Admin logout error:", error);
    return res.status(500).json({
      success: false,
      message: "Unable to record admin logout.",
    });
  }
};

module.exports = {
  login,
  getMe,
  logout,
};
