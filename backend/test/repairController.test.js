const test = require("node:test");
const assert = require("node:assert/strict");

const RepairJob = require("../src/models/RepairJob");
const AuditLog = require("../src/models/AuditLog");
const {
  createRepairJob,
  updateRepairJob,
  updateRepairJobStatusAsAdmin,
} = require("../src/repair/controllers/repairController");

const makeResponse = () => ({
  statusCode: undefined,
  body: undefined,
  status(code) {
    this.statusCode = code;
    return this;
  },
  json(body) {
    this.body = body;
    return this;
  },
});

test("repair registration stores customer and device details for the business", async () => {
  const originalCreate = RepairJob.create;
  let created;
  RepairJob.create = async (data) => {
    created = data;
    return { ...data, _id: "repair-job-1" };
  };

  try {
    const response = makeResponse();
    await createRepairJob(
      {
        business: { _id: "business-1" },
        user: { _id: "user-1" },
        body: {
          customerName: "A Customer",
          customerPhone: "0712345678",
          deviceType: "Phone",
          brand: "Samsung",
          model: "A-series",
          reportedProblem: "Cracked screen",
          estimatedCost: 250,
        },
      },
      response,
    );

    assert.equal(response.statusCode, 201);
    assert.equal(created.business, "business-1");
    assert.equal(created.receivedBy, "user-1");
    assert.equal(created.estimatedCost, 250);
    assert.equal(created.customerName, "A Customer");
  } finally {
    RepairJob.create = originalCreate;
  }
});

test("repair updates preserve payment limits and collection status", async () => {
  const originalFindOne = RepairJob.findOne;
  let saveCount = 0;
  const job = {
    _id: "507f1f77bcf86cd799439011",
    repairName: "Screen replacement",
    status: "in_progress",
    repairCost: 0,
    amountPaid: 0,
    async save() {
      saveCount += 1;
    },
    toObject() {
      return {
        status: this.status,
        repairCost: this.repairCost,
        amountPaid: this.amountPaid,
        customerName: this.customerName,
        balance: this.repairCost - this.amountPaid,
      };
    },
  };
  RepairJob.findOne = async () => job;

  try {
    const partialPaymentResponse = makeResponse();
    await updateRepairJob(
      {
        params: { jobId: "repair-job-1" },
        business: { _id: "business-1" },
        body: {
          status: "completed",
          repairCost: 200,
          amountPaid: 80,
          customerName: "Updated Customer",
        },
      },
      partialPaymentResponse,
    );
    assert.equal(partialPaymentResponse.statusCode, 200);
    assert.equal(partialPaymentResponse.body.job.balance, 120);
    assert.equal(partialPaymentResponse.body.job.paymentStatus, "partially_paid");
    assert.equal(partialPaymentResponse.body.job.customerName, "Updated Customer");

    const overpaymentResponse = makeResponse();
    await updateRepairJob(
      {
        params: { jobId: "repair-job-1" },
        business: { _id: "business-1" },
        body: { repairCost: 200, amountPaid: 201 },
      },
      overpaymentResponse,
    );
    assert.equal(overpaymentResponse.statusCode, 400);
    assert.equal(saveCount, 1);

    const collectionResponse = makeResponse();
    await updateRepairJob(
      {
        params: { jobId: "repair-job-1" },
        business: { _id: "business-1" },
        body: { status: "collected", amountPaid: 200 },
      },
      collectionResponse,
    );
    assert.equal(collectionResponse.statusCode, 200);
    assert.equal(collectionResponse.body.job.status, "collected");
    assert.equal(collectionResponse.body.job.balance, 0);
    assert.equal(collectionResponse.body.job.paymentStatus, "fully_paid");
    assert.equal(saveCount, 2);

    const collectedStatusResponse = makeResponse();
    await updateRepairJob(
      {
        params: { jobId: "repair-job-1" },
        business: { _id: "business-1" },
        body: { status: "completed" },
      },
      collectedStatusResponse,
    );
    assert.equal(collectedStatusResponse.statusCode, 409);
    assert.equal(job.status, "collected");
    assert.equal(saveCount, 2);

    job.status = "cancelled";
    const cancelledStatusResponse = makeResponse();
    await updateRepairJob(
      {
        params: { jobId: "repair-job-1" },
        business: { _id: "business-1" },
        body: { status: "completed" },
      },
      cancelledStatusResponse,
    );
    assert.equal(cancelledStatusResponse.statusCode, 409);
    assert.equal(job.status, "cancelled");
    assert.equal(saveCount, 2);
  } finally {
    RepairJob.findOne = originalFindOne;
  }
});

test("super admin can override a terminal repair status with an audit record", async () => {
  const unauthenticatedResponse = makeResponse();
  await updateRepairJobStatusAsAdmin(
    {
      params: {},
      body: { status: "completed" },
    },
    unauthenticatedResponse,
  );
  assert.equal(unauthenticatedResponse.statusCode, 403);

  const originalFindOne = RepairJob.findOne;
  const originalAuditCreate = AuditLog.create;
  let auditRecord;
  const job = {
    _id: "507f1f77bcf86cd799439011",
    business: "507f1f77bcf86cd799439012",
    repairName: "Screen replacement",
    status: "collected",
    async save() {},
    toObject() {
      return { _id: this._id, status: this.status };
    },
  };
  RepairJob.findOne = async () => job;
  AuditLog.create = async (record) => {
    auditRecord = record;
    return record;
  };

  try {
    const response = makeResponse();
    await updateRepairJobStatusAsAdmin(
      {
        params: {
          businessId: job.business,
          jobId: job._id,
        },
        admin: {
          _id: "507f1f77bcf86cd799439013",
          fullName: "Platform Admin",
        },
        body: { status: "completed" },
        ip: "127.0.0.1",
      },
      response,
    );

    assert.equal(response.statusCode, 200);
    assert.equal(response.body.job.status, "completed");
    assert.equal(auditRecord.action, "repair.status.override");
    assert.equal(auditRecord.metadata.previousStatus, "collected");
    assert.equal(auditRecord.metadata.newStatus, "completed");
  } finally {
    RepairJob.findOne = originalFindOne;
    AuditLog.create = originalAuditCreate;
  }
});
