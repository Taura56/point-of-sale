const Transaction = require("../../models/Transaction");
const ServiceEntry = require("../../models/ServiceEntry");
const Expense = require("../../models/Expense");

const DAY_MS = 24 * 60 * 60 * 1000;

const amount = (value) => {
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : 0;
};

const recordDate = (record, field) => {
  const date = new Date(record[field]);
  return Number.isFinite(date.getTime()) ? date : null;
};

const isInRange = (record, field, startDate, endDate) => {
  const date = recordDate(record, field);
  return date !== null && date >= startDate && date < endDate;
};

const isPaid = (record) =>
  record.paymentStatus === undefined ||
  record.paymentStatus === null ||
  record.paymentStatus === "paid";

const addToGroup = (groups, key, value) => {
  const group = groups.get(key) || { count: 0, amount: 0 };
  group.count += 1;
  group.amount += value;
  groups.set(key, group);
};

const buildCyberMetrics = ({
  startDate,
  endDate,
  transactions = [],
  serviceEntries = [],
  expenses = [],
  moduleKey,
  isMixed = false,
}) => {
  const periodTransactions = transactions.filter((record) =>
    isInRange(record, "createdAt", startDate, endDate),
  );
  const periodServiceEntries = serviceEntries.filter((record) =>
    isInRange(record, "createdAt", startDate, endDate),
  );
  const periodExpenses = expenses.filter((record) =>
    isInRange(record, "expenseDate", startDate, endDate) &&
    (!isMixed || record.module === moduleKey),
  );
  const paidTransactions = periodTransactions.filter(isPaid);

  const transactionCollected = paidTransactions.reduce(
    (total, record) => total + amount(record.totalAmount),
    0,
  );
  const transactionServiceRevenue = paidTransactions.reduce(
    (total, record) =>
      total + amount(record.serviceFee) * amount(record.quantity),
    0,
  );
  const externalFees = paidTransactions.reduce(
    (total, record) => total + amount(record.externalFee),
    0,
  );
  const serviceEntryRevenue = periodServiceEntries.reduce(
    (total, record) => total + amount(record.totalPrice),
    0,
  );
  const expenseTotal = periodExpenses.reduce(
    (total, record) => total + amount(record.amount),
    0,
  );
  const income = transactionCollected + serviceEntryRevenue;
  const grossProfit = transactionServiceRevenue + serviceEntryRevenue;
  const transactionCount = paidTransactions.length + periodServiceEntries.length;

  const categoryGroups = new Map();
  for (const expense of periodExpenses) {
    addToGroup(
      categoryGroups,
      expense.category || "other",
      amount(expense.amount),
    );
  }

  const paymentMethodGroups = new Map();
  for (const record of paidTransactions) {
    addToGroup(
      paymentMethodGroups,
      record.paymentMethod || "cash",
      amount(record.totalAmount),
    );
  }

  const paymentStatusGroups = new Map();
  for (const record of periodTransactions) {
    const status = record.paymentStatus || "paid";
    addToGroup(paymentStatusGroups, status, amount(record.totalAmount));
  }

  const serviceGroups = new Map();
  for (const transaction of paidTransactions) {
    const service = transaction.service;
    const name =
      typeof service === "object" && service !== null
        ? service.name
        : transaction.serviceName;
    addToGroup(
      serviceGroups,
      name || "Cyber service",
      amount(transaction.serviceFee) * amount(transaction.quantity),
    );
  }
  for (const entry of periodServiceEntries) {
    addToGroup(
      serviceGroups,
      entry.serviceName || "Cyber service",
      amount(entry.totalPrice),
    );
  }

  const daily = [];
  for (
    let dayStart = startDate.getTime();
    dayStart < endDate.getTime();
    dayStart += DAY_MS
  ) {
    const dayEnd = Math.min(dayStart + DAY_MS, endDate.getTime());
    const withinDay = (record, field) => {
      const date = recordDate(record, field);
      return date !== null && date.getTime() >= dayStart && date.getTime() < dayEnd;
    };
    const dayTransactions = paidTransactions.filter((record) =>
      withinDay(record, "createdAt"),
    );
    const dayServiceEntries = periodServiceEntries.filter((record) =>
      withinDay(record, "createdAt"),
    );
    const dayExpenses = periodExpenses.filter((record) =>
      withinDay(record, "expenseDate"),
    );
    const dayIncome =
      dayTransactions.reduce(
        (total, record) => total + amount(record.totalAmount),
        0,
      ) +
      dayServiceEntries.reduce(
        (total, record) => total + amount(record.totalPrice),
        0,
      );
    const dayGrossProfit =
      dayTransactions.reduce(
        (total, record) =>
          total + amount(record.serviceFee) * amount(record.quantity),
        0,
      ) +
      dayServiceEntries.reduce(
        (total, record) => total + amount(record.totalPrice),
        0,
      );
    const dayExpenseTotal = dayExpenses.reduce(
      (total, record) => total + amount(record.amount),
      0,
    );

    daily.push({
      date: new Date(dayStart).toISOString(),
      income: dayIncome,
      expenses: dayExpenseTotal,
      profit: dayGrossProfit - dayExpenseTotal,
      transactionCount: dayTransactions.length + dayServiceEntries.length,
    });
  }

  const sortedGroups = (groups) =>
    [...groups.entries()]
      .map(([name, value]) => ({ name, ...value }))
      .sort((left, right) => right.amount - left.amount);

  return {
    summary: {
      income,
      expenses: expenseTotal,
      grossProfit,
      netProfit: grossProfit - expenseTotal,
      transactionCount,
      externalFees,
    },
    collections: {
      transactions: {
        count: paidTransactions.length,
        collected: transactionCollected,
        serviceRevenue: transactionServiceRevenue,
        externalFees,
      },
      serviceEntries: {
        count: periodServiceEntries.length,
        revenue: serviceEntryRevenue,
      },
    },
    expenseBreakdown: {
      total: expenseTotal,
      byCategory: sortedGroups(categoryGroups),
    },
    paymentMethods: sortedGroups(paymentMethodGroups),
    paymentStatuses: sortedGroups(paymentStatusGroups),
    topServices: sortedGroups(serviceGroups),
    daily,
  };
};

const getCyberMetrics = async (
  businessId,
  startDate,
  endDate,
  { moduleKey, isMixed = false } = {},
) => {
  const transactionQuery = {
    business: businessId,
    createdAt: { $gte: startDate, $lt: endDate },
  };
  const expenseQuery = {
    business: businessId,
    expenseDate: { $gte: startDate, $lt: endDate },
    ...(isMixed && moduleKey ? { module: moduleKey } : {}),
  };

  const [transactions, serviceEntries, expenses] = await Promise.all([
    Transaction.find(transactionQuery).populate("service", "name").lean(),
    ServiceEntry.find(transactionQuery).lean(),
    Expense.find(expenseQuery).lean(),
  ]);

  return buildCyberMetrics({
    startDate,
    endDate,
    transactions,
    serviceEntries,
    expenses,
    moduleKey,
    isMixed,
  });
};

module.exports = {
  buildCyberMetrics,
  getCyberMetrics,
};
