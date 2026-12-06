const RepairJob = require("../../models/RepairJob");
const Expense = require("../../models/Expense");

const DAY_MS = 24 * 60 * 60 * 1000;
const REPAIR_STATUSES = [
  "received",
  "diagnosing",
  "waiting_for_approval",
  "waiting_for_parts",
  "in_progress",
  "completed",
  "collected",
  "cancelled",
];

const amount = (value) => {
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : 0;
};

const round = (value) => Math.round((value + Number.EPSILON) * 100) / 100;

const dateInRange = (value, startTime, endTime) => {
  const time = new Date(value).getTime();
  return Number.isFinite(time) && time >= startTime && time < endTime;
};

const buildRepairMetrics = ({
  jobs,
  expenses,
  statusSummary,
  startDate,
  endDate,
}) => {
  const startTime = startDate.getTime();
  const endTime = endDate.getTime();
  const periodJobs = jobs.filter(
    (job) =>
      job.status !== "cancelled" &&
      dateInRange(job.createdAt, startTime, endTime),
  );
  const periodExpenses = expenses.filter((expense) =>
    dateInRange(expense.expenseDate, startTime, endTime),
  );

  const jobAmounts = periodJobs.reduce(
    (totals, job) => {
      const finalCharge = amount(job.repairCost);
      totals.repairCharges += finalCharge;
      totals.finalCharges += finalCharge;
      totals.estimatedCharges += finalCharge > 0
        ? 0
        : amount(job.estimatedCost);
      totals.paidToDate += amount(job.amountPaid);
      totals.outstanding += Math.max(0, finalCharge - amount(job.amountPaid));
      return totals;
    },
    {
      repairCharges: 0,
      finalCharges: 0,
      estimatedCharges: 0,
      paidToDate: 0,
      outstanding: 0,
    },
  );

  const expenseByCategory = new Map();
  let expenseTotal = 0;
  for (const expense of periodExpenses) {
    const value = amount(expense.amount);
    const category = expense.category || "other";
    const summary = expenseByCategory.get(category) || { amount: 0, count: 0 };
    summary.amount += value;
    summary.count += 1;
    expenseByCategory.set(category, summary);
    expenseTotal += value;
  }

  const periodDays = Math.max(
    1,
    Math.min(366, Math.ceil((endTime - startTime) / DAY_MS)),
  );
  const daily = Array.from({ length: periodDays }, (_, index) => ({
    date: new Date(startTime + index * DAY_MS).toISOString(),
    repairCharges: 0,
    expenses: 0,
    netRecorded: 0,
  }));
  const dailyIndex = (value) =>
    Math.floor((new Date(value).getTime() - startTime) / DAY_MS);

  for (const job of periodJobs) {
    const index = dailyIndex(job.createdAt);
    if (daily[index]) daily[index].repairCharges += amount(job.repairCost);
  }
  for (const expense of periodExpenses) {
    const index = dailyIndex(expense.expenseDate);
    if (daily[index]) daily[index].expenses += amount(expense.amount);
  }
  for (const day of daily) {
    day.repairCharges = round(day.repairCharges);
    day.expenses = round(day.expenses);
    day.netRecorded = round(day.repairCharges - day.expenses);
  }

  const statusCounts = Object.fromEntries(
    REPAIR_STATUSES.map((status) => [status, amount(statusSummary[status])]),
  );
  const repairCharges = round(jobAmounts.repairCharges);
  const netRecorded = round(repairCharges - expenseTotal);

  return {
    period: {
      startDate: startDate.toISOString(),
      endDate: endDate.toISOString(),
    },
    jobs: {
      count: periodJobs.length,
      repairCharges,
      finalCharges: round(jobAmounts.finalCharges),
      estimatedCharges: round(jobAmounts.estimatedCharges),
      paidToDate: round(jobAmounts.paidToDate),
      outstanding: round(jobAmounts.outstanding),
      currentOutstanding: round(amount(statusSummary.currentOutstanding)),
      statusCounts,
    },
    expenses: {
      total: round(expenseTotal),
      byCategory: [...expenseByCategory.entries()].map(([category, value]) => ({
        category,
        amount: round(value.amount),
        count: value.count,
      })),
    },
    profit: {
      net: netRecorded,
    },
    daily,
  };
};

const getRepairMetrics = async (
  businessId,
  startDate,
  endDate,
  { moduleKey, isMixed = false } = {},
) => {
  const dateRange = { $gte: startDate, $lt: endDate };
  const expenseFilter = {
    business: businessId,
    expenseDate: dateRange,
    ...(isMixed && moduleKey ? { module: moduleKey } : {}),
  };
  const [jobs, expenses, statusGroups] = await Promise.all([
    RepairJob.find({
      business: businessId,
      createdAt: dateRange,
      status: { $ne: "cancelled" },
    }).lean(),
    Expense.find(expenseFilter).lean(),
    RepairJob.aggregate([
      { $match: { business: businessId } },
      {
        $project: {
          status: 1,
          charge: { $ifNull: ["$repairCost", 0] },
          amountPaid: { $ifNull: ["$amountPaid", 0] },
        },
      },
      {
        $group: {
          _id: "$status",
          count: { $sum: 1 },
          outstanding: {
            $sum: {
              $cond: [
                { $eq: ["$status", "cancelled"] },
                0,
                {
                  $max: [0, { $subtract: ["$charge", "$amountPaid"] }],
                },
              ],
            },
          },
        },
      },
    ]),
  ]);

  const statusSummary = { currentOutstanding: 0 };
  for (const group of statusGroups) {
    statusSummary[group._id] = group.count;
    statusSummary.currentOutstanding += amount(group.outstanding);
  }

  return buildRepairMetrics({
    jobs,
    expenses,
    statusSummary,
    startDate,
    endDate,
  });
};

module.exports = {
  buildRepairMetrics,
  getRepairMetrics,
};
