const RepairJob = require("../../models/RepairJob");
const mongoose = require("mongoose");
const User = require("../../models/User");
const { getRepairMetrics } = require("../services/repairReportingService");
const { getEnabledBusinessModules } = require("../../constants/businessModules");
const { logAdminAction } = require("../../services/adminAuditService");

const allowedRepairStatuses = [
  "received",
  "diagnosing",
  "waiting_for_approval",
  "waiting_for_parts",
  "in_progress",
  "completed",
  "collected",
  "cancelled",
];
const terminalRepairStatuses = ["collected", "cancelled"];

const getDateRange = (req) => {
  const { startDate, endDate } = req.query;
  if (startDate === undefined && endDate === undefined) {
    const start = new Date();
    start.setHours(0, 0, 0, 0);
    const end = new Date(start);
    end.setDate(end.getDate() + 1);
    return { start, end };
  }

  if (typeof startDate !== "string" || typeof endDate !== "string") {
    return null;
  }

  const start = new Date(startDate);
  const end = new Date(endDate);
  const rangeLength = end.getTime() - start.getTime();
  if (
    !Number.isFinite(start.getTime()) ||
    !Number.isFinite(end.getTime()) ||
    rangeLength <= 0 ||
    rangeLength > 366 * 24 * 60 * 60 * 1000
  ) {
    return null;
  }

  return { start, end };
};

const ensurePhoneRepairBusiness = (req, res) => {
  if (getEnabledBusinessModules(req.business).includes("phone_repair")) return true;

  res.status(403).json({
    success: false,
    message: "Phone Repair is not enabled for this business",
  });
  return false;
};

const loadRepairMetrics = async (req, res) => {
  if (!ensurePhoneRepairBusiness(req, res)) return null;

  const dateRange = getDateRange(req);
  if (!dateRange) {
    res.status(400).json({
      success: false,
      message: "A valid startDate and endDate range is required",
    });
    return null;
  }

  return getRepairMetrics(req.business._id, dateRange.start, dateRange.end, {
    moduleKey: "phone_repair",
    isMixed: req.business.businessType === "mixed",
  });
};

// Register a new repair job
const createRepairJob = async (req, res) => {
  try {
    const {
      repairName,
      price,
      customerName,
      customerPhone,
      deviceType,
      brand,
      model,
      reportedProblem,
      estimatedCost,
      notes,
    } = req.body || {};

    const normalizedRepairName =
      typeof repairName === "string" ? repairName.trim() : "";
    const legacyFields = [
      customerName,
      customerPhone,
      deviceType,
      brand,
      reportedProblem,
    ];
    const hasLegacyDetails = legacyFields.every(
      (field) => typeof field === "string" && field.trim(),
    );
    const priceValue = price ?? estimatedCost;
    const hasPrice =
      priceValue !== undefined &&
      priceValue !== null &&
      !(typeof priceValue === "string" && !priceValue.trim());

    if (!normalizedRepairName && !hasLegacyDetails) {
      return res.status(400).json({
        success: false,
        message: "Please provide a repair name",
      });
    }

    if (normalizedRepairName && !hasPrice) {
      return res.status(400).json({
        success: false,
        message: "Repair price is required",
      });
    }

    const estimate = priceValue === undefined || priceValue === null
      ? 0
      : Number(priceValue);

    if (!Number.isFinite(estimate) || estimate < 0) {
      return res.status(400).json({
        success: false,
        message: "Repair price must be a valid non-negative number",
      });
    }

    // Create repair job under the authenticated business
    const repairJob = await RepairJob.create({
      business: req.business._id,
      ...(normalizedRepairName ? { repairName: normalizedRepairName } : {}),
      customerName,
      customerPhone,
      deviceType,
      brand,
      model,
      reportedProblem,
      estimatedCost: estimate,
      receivedBy: req.user._id,
      notes,
    });

    return res.status(201).json({
      success: true,
      message: "Repair job registered successfully",
      data: repairJob,
    });
  } catch (error) {
    console.error("Create repair job error:", error.message);

    return res.status(500).json({
      success: false,
      message: "Failed to register repair job",
    });
  }
};

// Get all repair jobs for a business
const getRepairJobs = async (req, res) => {
  try {
    const jobs = await RepairJob.find({
      business: req.business._id,
    })
      .populate("receivedBy", "fullName")
      .populate("assignedTo", "fullName")
      .sort({ createdAt: -1 });

    return res.status(200).json({
      success: true,
      count: jobs.length,
      data: jobs,
    });
  } catch (error) {
    console.error("Get repair jobs error:", error.message);

    return res.status(500).json({
      success: false,
      message: "Failed to retrieve repair jobs",
    });
  }
};

// Update repair job status and financial details
const updateRepairJob = async (req, res) => {
  try {
    const {
      status,
      diagnosis,
      repairCost,
      amountPaid,
      assignedTo,
      notes,
      customerName,
      customerPhone,
      deviceType,
      brand,
      model,
      reportedProblem,
    } = req.body || {};

    const job = await RepairJob.findOne({
      _id: req.params.jobId,
      business: req.business._id,
    });

    if (!job) {
      return res.status(404).json({
        success: false,
        message: "Repair job not found",
      });
    }
    if (
      terminalRepairStatuses.includes(job.status) &&
      status !== undefined &&
      status !== job.status
    ) {
      return res.status(409).json({
        success: false,
        message:
          "A collected or cancelled repair status cannot be changed. Contact a super admin for corrections.",
      });
    }
    if (job.status === "cancelled") {
      return res.status(400).json({
        success: false,
        message: "Cannot update a cancelled repair job",
      });
    }

    if (status !== undefined) {
      if (!allowedRepairStatuses.includes(status)) {
        return res.status(400).json({
          success: false,
          message: "Invalid repair status",
        });
      }

      job.status = status;
    }

    for (const [field, value] of Object.entries({
      diagnosis,
      notes,
      customerName,
      customerPhone,
      deviceType,
      brand,
      model,
      reportedProblem,
    })) {
      if (value === undefined) continue;
      if (typeof value !== "string") {
        return res.status(400).json({
          success: false,
          message: `${field} must be a string`,
        });
      }
      job[field] = value;
    }

    if (repairCost !== undefined) {
      const cost = Number(repairCost);

      if (!Number.isFinite(cost) || cost < 0) {
        return res.status(400).json({
          success: false,
          message: "Repair cost must be a valid non-negative number",
        });
      }

      job.repairCost = cost;
    }

    if (amountPaid !== undefined) {
      const paid = Number(amountPaid);

      if (!Number.isFinite(paid) || paid < 0) {
        return res.status(400).json({
          success: false,
          message: "Amount paid must be a valid non-negative number",
        });
      }

      job.amountPaid = paid;
    }

    // Prevent recording payments above the repair cost
    if (job.amountPaid > job.repairCost) {
      return res.status(400).json({
        success: false,
        message: "Amount paid cannot exceed the repair cost",
      });
    }

    if (assignedTo !== undefined) {
      if (assignedTo === null || assignedTo === "") {
        job.assignedTo = null;
      } else {
        if (!mongoose.Types.ObjectId.isValid(assignedTo)) {
          return res.status(400).json({
            success: false,
            message: "Invalid technician ID",
          });
        }

        const technician = await User.findOne({
          _id: assignedTo,
          status: "active",
          memberships: {
            $elemMatch: {
              business: req.business._id,
              status: "active",
            },
          },
        });

        if (!technician) {
          return res.status(404).json({
            success: false,
            message: "Technician is not an active member of this business",
          });
        }

        job.assignedTo = technician._id;
      }
    }

    await job.save();

    const balance = Math.max(0, job.repairCost - job.amountPaid);

    let paymentStatus = "unpaid";

    if (job.amountPaid > 0 && job.amountPaid < job.repairCost) {
      paymentStatus = "partially_paid";
    } else if (job.amountPaid >= job.repairCost && job.repairCost > 0) {
      paymentStatus = "fully_paid";
    }

    return res.status(200).json({
      success: true,
      message: "Repair job updated successfully",
      job: {
        ...job.toObject(),
        balance,
        paymentStatus,
      },
    });
  } catch (error) {
    console.error("Update repair job error:", error.message);

    return res.status(500).json({
      success: false,
      message: "Failed to update repair job",
    });
  }
};

const updateRepairJobStatusAsAdmin = async (req, res) => {
  if (!req.admin) {
    return res.status(403).json({
      success: false,
      message: "Super admin authentication is required.",
    });
  }

  const { businessId, jobId } = req.params;
  if (
    !mongoose.Types.ObjectId.isValid(businessId) ||
    !mongoose.Types.ObjectId.isValid(jobId)
  ) {
    return res.status(400).json({
      success: false,
      message: "Invalid business or repair job ID",
    });
  }

  const { status } = req.body || {};
  if (!allowedRepairStatuses.includes(status)) {
    return res.status(400).json({
      success: false,
      message: "Invalid repair status",
    });
  }

  try {
    const job = await RepairJob.findOne({
      _id: jobId,
      business: businessId,
    });
    if (!job) {
      return res.status(404).json({
        success: false,
        message: "Repair job not found",
      });
    }

    const previousStatus = job.status;
    job.status = status;
    await job.save();
    await logAdminAction({
      actorId: req.admin._id,
      actorName: req.admin.fullName,
      action: "repair.status.override",
      entityType: "RepairJob",
      entityId: job._id,
      entityName: job.repairName || job._id.toString(),
      description: `Changed repair status from ${previousStatus} to ${status}`,
      metadata: { businessId, previousStatus, newStatus: status },
      ipAddress: req.ip,
    });

    return res.status(200).json({
      success: true,
      message: "Repair status updated by super admin.",
      job: job.toObject(),
    });
  } catch (error) {
    console.error("Super admin repair status update error:", error);
    return res.status(500).json({
      success: false,
      message: "Failed to update repair status",
    });
  }
};

const getRepairDashboard = async (req, res) => {
  try {
    const metrics = await loadRepairMetrics(req, res);
    if (!metrics) return;

    return res.status(200).json({
      success: true,
      data: metrics,
    });
  } catch (error) {
    console.error("Get Phone Repair dashboard error:", error);
    return res.status(500).json({
      success: false,
      message: "Failed to retrieve Phone Repair dashboard",
    });
  }
};

const getRepairReports = async (req, res) => {
  try {
    const metrics = await loadRepairMetrics(req, res);
    if (!metrics) return;

    return res.status(200).json({
      success: true,
      data: metrics,
    });
  } catch (error) {
    console.error("Get Phone Repair reports error:", error);
    return res.status(500).json({
      success: false,
      message: "Failed to retrieve Phone Repair reports",
    });
  }
};

module.exports = {
  createRepairJob,
  getRepairJobs,
  updateRepairJob,
  updateRepairJobStatusAsAdmin,
  getRepairDashboard,
  getRepairReports,
};