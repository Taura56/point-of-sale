const mongoose = require("mongoose");
const User = require("../models/User");
const Business = require("../models/Business");
const { logAdminAction } = require("../services/adminAuditService");

const isCurrentAdministrator = (req, userId) =>
  userId === req.admin._id.toString();

const getUsers = async (req, res) => {
  try {
    const {
      page = 1,
      limit = 20,
      search,
      status,
      sortBy = "createdAt",
      sortOrder = "desc",
    } = req.query;

    const filter = {};
    if (status && ["active", "suspended"].includes(status)) {
      filter.status = status;
    }
    if (search) {
      filter.$or = [
        { fullName: { $regex: search, $options: "i" } },
        { email: { $regex: search, $options: "i" } },
        { phone: { $regex: search, $options: "i" } },
      ];
    }

    const sort = {};
    sort[sortBy] = sortOrder === "asc" ? 1 : -1;

    const skip = (parseInt(page) - 1) * parseInt(limit);

    const [users, total] = await Promise.all([
      User.find(filter)
        .sort(sort)
        .skip(skip)
        .limit(parseInt(limit))
        .select("-password"),
      User.countDocuments(filter),
    ]);

    return res.status(200).json({
      success: true,
      data: {
        users: users.map((u) => ({
          id: u._id,
          fullName: u.fullName,
          email: u.email,
          phone: u.phone,
          status: u.status,
          createdAt: u.createdAt,
          memberships: u.memberships.map((m) => ({
            businessId: m.business,
            role: m.role,
            status: m.status,
          })),
        })),
        pagination: {
          page: parseInt(page),
          limit: parseInt(limit),
          total,
          pages: Math.ceil(total / parseInt(limit)),
        },
      },
    });
  } catch (error) {
    console.error("Get users error:", error);
    return res.status(500).json({
      success: false,
      message: "Failed to retrieve users",
    });
  }
};

const getUserDetails = async (req, res) => {
  try {
    const { userId } = req.params;

    if (!mongoose.Types.ObjectId.isValid(userId)) {
      return res.status(400).json({
        success: false,
        message: "Invalid user ID",
      });
    }

    const user = await User.findById(userId).select("-password");
    if (!user) {
      return res.status(404).json({
        success: false,
        message: "User not found",
      });
    }

    const ownedBusinesses = await Business.find({ owner: user._id }).select(
      "name businessType status createdAt enabledModules"
    );

    return res.status(200).json({
      success: true,
      data: {
        id: user._id,
        fullName: user.fullName,
        email: user.email,
        phone: user.phone,
        status: user.status,
        createdAt: user.createdAt,
        updatedAt: user.updatedAt,
        memberships: user.memberships.map((m) => ({
          businessId: m.business,
          role: m.role,
          status: m.status,
        })),
        ownedBusinesses,
      },
    });
  } catch (error) {
    console.error("Get user details error:", error);
    return res.status(500).json({
      success: false,
      message: "Failed to retrieve user details",
    });
  }
};

const createUser = async (req, res) => {
  const { fullName, email, phone, password, businessId, role } = req.body || {};
  if (
    typeof fullName !== "string" ||
    !fullName.trim() ||
    typeof email !== "string" ||
    !email.trim() ||
    typeof password !== "string" ||
    !password
  ) {
    return res.status(400).json({ success: false, message: "Full name, email, and password are required" });
  }
  if (password.length < 8) {
    return res.status(400).json({ success: false, message: "Password must contain at least 8 characters" });
  }
  if ((businessId && !role) || (!businessId && role)) {
    return res.status(400).json({ success: false, message: "Select both a business and a role to create a business membership" });
  }
  const normalizedEmail = email.trim().toLowerCase();
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(normalizedEmail)) {
    return res.status(400).json({ success: false, message: "Enter a valid email address" });
  }
  try {
    const existingUser = await User.findOne({ email: normalizedEmail });
    if (existingUser) {
      return res.status(409).json({ success: false, message: "An account with this email already exists" });
    }
    const user = new User({ fullName: fullName.trim(), email: normalizedEmail, phone: phone?.trim() || "", password, status: "active" });
    let createdUser;
    if (businessId && role) {
      const session = await mongoose.startSession();
      try {
        await session.withTransaction(async () => {
          if (!mongoose.Types.ObjectId.isValid(businessId)) { const err = new Error("Invalid business ID"); err.statusCode = 400; throw err; }
          const business = await Business.findById(businessId).session(session);
          if (!business) { const err = new Error("Business not found"); err.statusCode = 404; throw err; }
          if (!["owner", "manager", "employee"].includes(role)) { const err = new Error("Invalid role"); err.statusCode = 400; throw err; }
          if (role === "owner" && business.owner) { const err = new Error("This business already has an owner"); err.statusCode = 409; throw err; }
          user.memberships.push({ business: businessId, role, status: "active" });
          if (role === "owner" && !business.owner) { business.owner = user._id; await business.save({ session }); }
          await user.save({ session });
        });
      } finally {
        await session.endSession();
      }
      createdUser = user;
    } else {
      await user.save();
      createdUser = user;
    }
    await logAdminAction({ actorId: req.admin._id, actorName: req.admin.fullName, action: "user.create", entityType: "User", entityId: createdUser._id, entityName: createdUser.fullName, description: `Created user account ${createdUser.email}`, metadata: { businessId, role }, ipAddress: req.ip });
    return res.status(201).json({ success: true, message: "User account created successfully", data: { id: createdUser._id, fullName: createdUser.fullName, email: createdUser.email, phone: createdUser.phone, status: createdUser.status, memberships: createdUser.memberships } });
  } catch (error) {
    console.error("Create user error:", error);
    if (error.code === 11000) { return res.status(409).json({ success: false, message: "An account with this email already exists" }); }
    return res.status(error.statusCode || 500).json({ success: false, message: error.message || "Failed to create user account" });
  }
};

const updateUser = async (req, res) => {
  const { userId } = req.params;
  const { fullName, email, phone, status } = req.body || {};
  if (!mongoose.Types.ObjectId.isValid(userId)) {
    return res.status(400).json({ success: false, message: "Invalid user ID" });
  }
  if (isCurrentAdministrator(req, userId)) {
    return res.status(403).json({ success: false, message: "The authenticated administrator account cannot be modified here" });
  }
  try {
    const user = await User.findById(userId);
    if (!user) { return res.status(404).json({ success: false, message: "User not found" }); }
    if (fullName !== undefined) { if (typeof fullName !== "string" || !fullName.trim()) { return res.status(400).json({ success: false, message: "Full name cannot be empty" }); } user.fullName = fullName.trim(); }
    if (email !== undefined) {
      if (typeof email !== "string") { return res.status(400).json({ success: false, message: "Enter a valid email address" }); }
      const normalizedEmail = email.trim().toLowerCase();
      if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(normalizedEmail)) { return res.status(400).json({ success: false, message: "Enter a valid email address" }); }
      const existingUser = await User.findOne({ email: normalizedEmail, _id: { $ne: userId } });
      if (existingUser) { return res.status(409).json({ success: false, message: "An account with this email already exists" }); }
      user.email = normalizedEmail;
    }
    if (phone !== undefined) { if (typeof phone !== "string") { return res.status(400).json({ success: false, message: "Invalid phone number" }); } user.phone = phone.trim(); }
    if (status !== undefined) { if (!["active", "suspended"].includes(status)) { return res.status(400).json({ success: false, message: "Invalid status" }); } user.status = status; }
    await user.save();
    await logAdminAction({ actorId: req.admin._id, actorName: req.admin.fullName, action: "user.update", entityType: "User", entityId: user._id, entityName: user.fullName, description: `Updated user account ${user.email}`, metadata: { updatedFields: Object.keys(req.body || {}) }, ipAddress: req.ip });
    return res.status(200).json({ success: true, message: "User account updated successfully", data: { id: user._id, fullName: user.fullName, email: user.email, phone: user.phone, status: user.status } });
  } catch (error) {
    console.error("Update user error:", error);
    if (error.code === 11000) { return res.status(409).json({ success: false, message: "An account with this email already exists" }); }
    return res.status(500).json({ success: false, message: "Failed to update user account" });
  }
};

const updateUserRole = async (req, res) => {
  const { userId } = req.params;
  const { businessId, role, transferOwnerTo } = req.body || {};

  if (!mongoose.Types.ObjectId.isValid(userId) || !mongoose.Types.ObjectId.isValid(businessId)) {
    return res.status(400).json({ success: false, message: "Invalid user or business ID" });
  }
  if (isCurrentAdministrator(req, userId)) {
    return res.status(403).json({ success: false, message: "The authenticated administrator account cannot be modified here" });
  }
  if (!["owner", "manager", "employee"].includes(role)) {
    return res.status(400).json({ success: false, message: "Invalid business role" });
  }

  const session = await mongoose.startSession();
  try {
    let updatedUser;
    await session.withTransaction(async () => {
      const user = await User.findById(userId).session(session);
      if (!user) {
        const error = new Error("User not found");
        error.statusCode = 404;
        throw error;
      }
      const business = await Business.findById(businessId).session(session);
      if (!business) {
        const error = new Error("Business not found");
        error.statusCode = 404;
        throw error;
      }
      const membership = user.memberships.find(
        (item) => item.business.toString() === businessId,
      );

      if (role === "owner" && business.owner && business.owner.toString() !== userId) {
        const error = new Error("This business already has a different owner");
        error.statusCode = 409;
        throw error;
      }
      if (role !== "owner" && business.owner?.toString() === userId) {
        if (!mongoose.Types.ObjectId.isValid(transferOwnerTo) || transferOwnerTo === userId) {
          const error = new Error("Choose an active user to receive business ownership before changing this owner's role");
          error.statusCode = 409;
          throw error;
        }
        const newOwner = await User.findById(transferOwnerTo).session(session);
        if (!newOwner || newOwner.status !== "active") {
          const error = new Error("The new business owner must be an active user");
          error.statusCode = 400;
          throw error;
        }
        const ownerMembership = newOwner.memberships.find(
          (item) => item.business.toString() === businessId,
        );
        if (ownerMembership) {
          ownerMembership.role = "owner";
          ownerMembership.status = "active";
        } else {
          newOwner.memberships.push({
            business: businessId,
            role: "owner",
            status: "active",
          });
        }
        business.owner = newOwner._id;
        await newOwner.save({ session });
        await business.save({ session });
      }

      if (membership) {
        membership.role = role;
        membership.status = "active";
      } else {
        user.memberships.push({ business: businessId, role, status: "active" });
      }
      if (role === "owner") {
        business.owner = user._id;
        await business.save({ session });
      }
      await user.save({ session });
      updatedUser = user;
    });

    await logAdminAction({
      actorId: req.admin._id,
      actorName: req.admin.fullName,
      action: "user.role.update",
      entityType: "User",
      entityId: updatedUser._id,
      entityName: updatedUser.fullName,
      description: `Assigned ${role} role in business ${businessId} to ${updatedUser.email}`,
      metadata: { businessId, role, transferOwnerTo },
      ipAddress: req.ip,
    });

    return res.status(200).json({
      success: true,
      message: "Business role updated successfully",
      data: {
        id: updatedUser._id,
        memberships: updatedUser.memberships.map((item) => ({
          businessId: item.business,
          role: item.role,
          status: item.status,
        })),
      },
    });
  } catch (error) {
    console.error("Update user role error:", error);
    return res.status(error.statusCode || 500).json({
      success: false,
      message: error.message || "Failed to update user role",
    });
  } finally {
    await session.endSession();
  }
};

const suspendUser = async (req, res) => {
  const { userId } = req.params;
  const { reason } = req.body || {};
  if (!mongoose.Types.ObjectId.isValid(userId)) {
    return res.status(400).json({ success: false, message: "Invalid user ID" });
  }
  if (isCurrentAdministrator(req, userId)) {
    return res.status(403).json({ success: false, message: "The authenticated administrator account cannot be modified here" });
  }
  try {
    const user = await User.findById(userId);
    if (!user) { return res.status(404).json({ success: false, message: "User not found" }); }
    if (user.status === "suspended") { return res.status(400).json({ success: false, message: "User is already suspended" }); }
    user.status = "suspended";
    await user.save();
    await logAdminAction({ actorId: req.admin._id, actorName: req.admin.fullName, action: "user.suspend", entityType: "User", entityId: user._id, entityName: user.fullName, description: `Suspended user account ${user.email}${reason ? ": " + reason : ""}`, metadata: { reason }, ipAddress: req.ip });
    return res.status(200).json({ success: true, message: "User account suspended successfully", data: { id: user._id, fullName: user.fullName, email: user.email, status: user.status } });
  } catch (error) {
    console.error("Suspend user error:", error);
    return res.status(500).json({ success: false, message: "Failed to suspend user account" });
  }
};

const reactivateUser = async (req, res) => {
  const { userId } = req.params;
  if (!mongoose.Types.ObjectId.isValid(userId)) {
    return res.status(400).json({ success: false, message: "Invalid user ID" });
  }
  if (isCurrentAdministrator(req, userId)) {
    return res.status(403).json({ success: false, message: "The authenticated administrator account cannot be modified here" });
  }
  try {
    const user = await User.findById(userId);
    if (!user) { return res.status(404).json({ success: false, message: "User not found" }); }
    if (user.status === "active") { return res.status(400).json({ success: false, message: "User is already active" }); }
    user.status = "active";
    await user.save();
    await logAdminAction({ actorId: req.admin._id, actorName: req.admin.fullName, action: "user.reactivate", entityType: "User", entityId: user._id, entityName: user.fullName, description: `Reactivated user account ${user.email}`, ipAddress: req.ip });
    return res.status(200).json({ success: true, message: "User account reactivated successfully", data: { id: user._id, fullName: user.fullName, email: user.email, status: user.status } });
  } catch (error) {
    console.error("Reactivate user error:", error);
    return res.status(500).json({ success: false, message: "Failed to reactivate user account" });
  }
};

const resetUserPassword = async (req, res) => {
  const { userId } = req.params;
  const { newPassword } = req.body || {};
  if (!mongoose.Types.ObjectId.isValid(userId)) {
    return res.status(400).json({ success: false, message: "Invalid user ID" });
  }
  if (isCurrentAdministrator(req, userId)) {
    return res.status(403).json({ success: false, message: "The authenticated administrator account cannot be modified here" });
  }
  if (!newPassword || newPassword.length < 8) {
    return res.status(400).json({ success: false, message: "New password must contain at least 8 characters" });
  }
  try {
    const user = await User.findById(userId);
    if (!user) { return res.status(404).json({ success: false, message: "User not found" }); }
    user.password = newPassword;
    await user.save();
    await logAdminAction({ actorId: req.admin._id, actorName: req.admin.fullName, action: "user.password_reset", entityType: "User", entityId: user._id, entityName: user.fullName, description: `Admin-initiated password reset for user ${user.email}`, ipAddress: req.ip });
    return res.status(200).json({ success: true, message: "Password reset successfully" });
  } catch (error) {
    console.error("Reset user password error:", error);
    return res.status(500).json({ success: false, message: "Failed to reset password" });
  }
};

const deleteUser = async (req, res) => {
  const { userId } = req.params;
  const { confirm, transferBusinessTo } = req.body || {};
  if (!mongoose.Types.ObjectId.isValid(userId)) {
    return res.status(400).json({ success: false, message: "Invalid user ID" });
  }
  if (isCurrentAdministrator(req, userId)) {
    return res.status(403).json({ success: false, message: "The authenticated administrator account cannot be modified here" });
  }
  if (confirm !== true) {
    return res.status(400).json({ success: false, message: "Confirmation required to delete user account" });
  }
  const session = await mongoose.startSession();
  try {
    await session.withTransaction(async () => {
      const user = await User.findById(userId).session(session);
      if (!user) { const err = new Error("User not found"); err.statusCode = 404; throw err; }
      const ownedBusinesses = await Business.find({ owner: user._id }).session(session);
      if (ownedBusinesses.length > 0) {
        if (!transferBusinessTo) { const err = new Error("Cannot delete user who owns businesses. Transfer ownership first or specify transferBusinessTo."); err.statusCode = 400; throw err; }
        if (!mongoose.Types.ObjectId.isValid(transferBusinessTo)) { const err = new Error("Invalid transfer target user ID"); err.statusCode = 400; throw err; }
        if (transferBusinessTo === userId) { const err = new Error("Choose a different user to receive business ownership"); err.statusCode = 400; throw err; }
        const newOwner = await User.findById(transferBusinessTo).session(session);
        if (!newOwner) { const err = new Error("Transfer target user not found"); err.statusCode = 404; throw err; }
        if (newOwner.status !== "active") { const err = new Error("Business ownership can only be transferred to an active user"); err.statusCode = 400; throw err; }
        for (const business of ownedBusinesses) {
          const membership = newOwner.memberships.find(
            (item) => item.business.toString() === business._id.toString(),
          );
          if (membership) {
            membership.role = "owner";
            membership.status = "active";
          } else {
            newOwner.memberships.push({
              business: business._id,
              role: "owner",
              status: "active",
            });
          }
        }
        await newOwner.save({ session });
        await Business.updateMany(
          { owner: user._id },
          { $set: { owner: newOwner._id } },
          { session },
        );
      }
      await User.deleteOne({ _id: userId }, { session });
    });
    await session.endSession();
    await logAdminAction({ actorId: req.admin._id, actorName: req.admin.fullName, action: "user.delete", entityType: "User", entityId: userId, entityName: "Deleted User", description: "Permanently deleted user account", ipAddress: req.ip });
    return res.status(200).json({ success: true, message: "User account deleted successfully" });
  } catch (error) {
    await session.endSession();
    console.error("Delete user error:", error);
    return res.status(error.statusCode || 500).json({ success: false, message: error.message || "Failed to delete user account" });
  }
};

module.exports = { getUsers, getUserDetails, createUser, updateUser, updateUserRole, suspendUser, reactivateUser, resetUserPassword, deleteUser };
