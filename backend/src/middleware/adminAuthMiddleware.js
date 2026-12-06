
const jwt = require("jsonwebtoken");
const Admin = require("../models/Admin");

const protectAdmin = async (req, res, next) => {
  const authHeader = req.headers.authorization;

  if (!authHeader || !authHeader.startsWith("Bearer ")) {
    return res.status(401).json({
      success: false,
      message: "Admin authentication required.",
    });
  }

  const token = authHeader.split(" ")[1];

  if (!process.env.ADMIN_JWT_SECRET) {
    return res.status(500).json({
      success: false,
      message: "Admin authentication is not configured.",
    });
  }

  let decoded;
  try {
    decoded = jwt.verify(
      token,
      process.env.ADMIN_JWT_SECRET
    );
  } catch (error) {
    return res.status(401).json({
      success: false,
      message: "Invalid or expired admin authentication token.",
    });
  }

  if (
    decoded.tokenType !== "admin" ||
    !decoded.adminId ||
    !Number.isInteger(decoded.sessionVersion)
  ) {
    return res.status(401).json({
      success: false,
      message: "Invalid admin authentication token.",
    });
  }

  const admin = await Admin.findById(decoded.adminId);

  if (
    !admin ||
    admin.status !== "active" ||
    admin.tokenVersion !== decoded.sessionVersion
  ) {
    return res.status(401).json({
      success: false,
      message: "Admin account is invalid or inactive.",
    });
  }

  req.admin = admin;

  return next();
};

module.exports = { protectAdmin };
