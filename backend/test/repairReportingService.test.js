const test = require("node:test");
const assert = require("node:assert/strict");

const {
  buildRepairMetrics,
  getRepairMetrics,
} = require("../src/repair/services/repairReportingService");
const { getRepairReports } = require("../src/repair/controllers/repairController");
const RepairJob = require("../src/models/RepairJob");
const Expense = require("../src/models/Expense");

const startDate = new Date("2025-03-01T00:00:00.000Z");
const endDate = new Date("2025-03-03T00:00:00.000Z");

test("Phone Repair report totals respect the period and separate collections", () => {
  const metrics = buildRepairMetrics({
    startDate,
    endDate,
    jobs: [
      {
        createdAt: "2025-03-01T10:00:00.000Z",
        status: "in_progress",
        repairCost: 100,
        estimatedCost: 120,
        amountPaid: 40,
      },
      {
        createdAt: "2025-03-02T10:00:00.000Z",
        status: "completed",
        repairCost: 0,
        estimatedCost: 50,
        amountPaid: 0,
      },
      {
        createdAt: "2025-03-01T11:00:00.000Z",
        status: "cancelled",
        repairCost: 200,
        amountPaid: 0,
      },
      {
        createdAt: "2025-03-04T10:00:00.000Z",
        status: "collected",
        repairCost: 900,
        amountPaid: 900,
      },
    ],
    expenses: [
      { expenseDate: "2025-03-01T15:00:00.000Z", amount: 10, category: "rent" },
      { expenseDate: "2025-03-04T15:00:00.000Z", amount: 700, category: "rent" },
    ],
    statusSummary: {
      in_progress: 2,
      completed: 1,
      cancelled: 1,
      currentOutstanding: 75,
    },
  });

  assert.equal(metrics.jobs.count, 2);
  assert.equal(metrics.jobs.repairCharges, 100);
  assert.equal(metrics.jobs.estimatedCharges, 50);
  assert.equal(metrics.jobs.paidToDate, 40);
  assert.equal(metrics.jobs.outstanding, 60);
  assert.equal(metrics.expenses.total, 10);
  assert.equal(metrics.profit.net, 90);
  assert.equal(Object.hasOwn(metrics.profit, "gross"), false);
  assert.equal(metrics.jobs.currentOutstanding, 75);
  assert.equal(metrics.daily.length, 2);
  assert.equal(metrics.daily[0].netRecorded, 90);
  assert.equal(metrics.daily[1].repairCharges, 0);
  assert.equal(metrics.daily[1].netRecorded, 0);
  assert.equal(Object.hasOwn(metrics, "sales"), false);
  assert.equal(Object.hasOwn(metrics, "inventory"), false);
});

test("Phone Repair reports refuse Mixed businesses without Repair enabled", async () => {
  let statusCode;
  let responseBody;
  const response = {
    status(code) {
      statusCode = code;
      return this;
    },
    json(body) {
      responseBody = body;
      return this;
    },
  };

  await getRepairReports(
    {
      business: {
        businessType: "mixed",
        enabledModules: ["cybercafe", "mtush"],
      },
      query: {},
    },
    response,
  );

  assert.equal(statusCode, 403);
  assert.equal(responseBody.success, false);
});

test("Phone Repair report queries only repair jobs and expenses for the business period", async () => {
  const originals = {
    repairFind: RepairJob.find,
    repairAggregate: RepairJob.aggregate,
    expenseFind: Expense.find,
  };
  const queries = {};
  const records = {
    jobs: [
      {
        createdAt: "2025-03-01T10:00:00.000Z",
        status: "completed",
        repairCost: 100,
        amountPaid: 50,
      },
    ],
    expenses: [{ expenseDate: "2025-03-01T15:00:00.000Z", amount: 10 }],
  };
  const queryResult = (name, result) => (query) => {
    queries[name] = query;
    return {
      async lean() {
        return result;
      },
    };
  };

  RepairJob.find = queryResult("jobs", records.jobs);
  RepairJob.aggregate = async (pipeline) => {
    queries.statusPipeline = pipeline;
    return [{ _id: "completed", count: 1, outstanding: 50 }];
  };
  Expense.find = queryResult("expenses", records.expenses);

  try {
    const metrics = await getRepairMetrics("business-1", startDate, endDate);
    for (const name of ["jobs", "expenses"]) {
      assert.equal(queries[name].business, "business-1");
    }
    assert.deepEqual(queries.jobs.createdAt, {
      $gte: startDate,
      $lt: endDate,
    });

    assert.deepEqual(queries.expenses.expenseDate, {
      $gte: startDate,
      $lt: endDate,
    });
    assert.equal(metrics.jobs.count, 1);
    assert.equal(metrics.jobs.currentOutstanding, 50);
    assert.equal(metrics.jobs.repairCharges, 100);
    assert.equal(metrics.expenses.total, 10);
    assert.equal(metrics.profit.net, 90);
    assert.equal(Object.hasOwn(metrics, "sales"), false);
    assert.equal(Object.hasOwn(metrics, "inventory"), false);
  } finally {
    RepairJob.find = originals.repairFind;
    RepairJob.aggregate = originals.repairAggregate;
    Expense.find = originals.expenseFind;
  }
});

test("Mixed Phone Repair reporting queries only Repair expenses", async () => {
  const originalFind = Expense.find;
  const originalJobsFind = RepairJob.find;
  const originalAggregate = RepairJob.aggregate;
  let expenseQuery;
  Expense.find = (query) => {
    expenseQuery = query;
    return { lean: async () => [] };
  };
  RepairJob.find = () => ({ lean: async () => [] });
  RepairJob.aggregate = async () => [];

  try {
    await getRepairMetrics("mixed-business", startDate, endDate, {
      moduleKey: "phone_repair",
      isMixed: true,
    });
    assert.equal(expenseQuery.business, "mixed-business");
    assert.equal(expenseQuery.module, "phone_repair");
  } finally {
    Expense.find = originalFind;
    RepairJob.find = originalJobsFind;
    RepairJob.aggregate = originalAggregate;
  }
});
