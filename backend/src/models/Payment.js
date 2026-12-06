const mongoose = require("mongoose");

const paymentSchema = new mongoose.Schema(
  {
    reference: {
      type: String,
      required: true,
      unique: true,
      trim: true,
      index: true,
    },
    business: {
      type: mongoose.Schema.Types.ObjectId,
      ref: "Business",
      required: true,
      index: true,
    },
    user: {
      type: mongoose.Schema.Types.ObjectId,
      ref: "User",
      required: true,
    },
    amount: {
      type: Number,
      required: true,
      min: 0,
    },
    currency: {
      type: String,
      default: "KES",
      trim: true,
    },
    paymentMethod: {
      type: String,
      enum: ["cash", "mpesa", "bank", "card", "other"],
      required: true,
    },
    status: {
      type: String,
      enum: ["pending", "successful", "failed", "refunded"],
      default: "pending",
      index: true,
    },
    subscription: {
      type: mongoose.Schema.Types.ObjectId,
      ref: "BusinessSubscription",
    },
    description: {
      type: String,
      trim: true,
    },
    transactionDate: {
      type: Date,
      required: true,
      default: Date.now,
      index: true,
    },
    recordedBy: {
      type: mongoose.Schema.Types.ObjectId,
      ref: "Admin",
    },
    metadata: {
      type: mongoose.Schema.Types.Mixed,
      default: {},
    },
  },
  { timestamps: true }
);

paymentSchema.index({ business: 1, status: 1, transactionDate: -1 });
paymentSchema.index({ user: 1, transactionDate: -1 });

module.exports = mongoose.model("Payment", paymentSchema);