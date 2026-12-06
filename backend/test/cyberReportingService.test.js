const test = require("node:test");
const assert = require("node:assert/strict");

const {
  buildCyberMetrics,
  getCyberMetrics,
} = require("../src/cyber/services/cyberReportingService");
const Transaction = require("../src/models/Transaction");
const ProductSale = require("../src/models/ProductSale");
const ServiceEntry = require("../src/models/ServiceEntry");
const Expense = require("../src/models/Expense");

const startDate = new Date("2025-03-01T00:00:00.000Z");
const endDate = new Date("2025-03-03T00:00:00.000Z");

const records = {
  transactions: [
    {
      createdAt: "2025-03-01T10:00:00.000Z",
      paymentStatus: "paid",
      service: { name: "Printing" },
      serviceFee: 5,
      quantity: 2,
      externalFee: 2.5,
      totalAmount: 12.5,
      paymentMethod: "cash",
    },
    {
      createdAt: "2025-03-01T11:00:00.000Z",
      paymentStatus: "pending",
      serviceFee: 50,
      quantity: 2,
      totalAmount: 100,
      paymentMethod: "mpesa",
    },
    {
      createdAt: "2025-03-01T12:00:00.000Z",
      paymentStatus: "cancelled",
      serviceFee: 25,
      quantity: 2,
      totalAmount: 50,
    },
  ],
  productSales: [
    {
      createdAt: "2025-03-02T10:00:00.000Z",
      paymentStatus: "paid",
      productName: "USB drive",
      quantity: 2,
      totalAmount: 30,
      profitPerUnit: 8,
      paymentMethod: "cash",
    },
    {
      createdAt: "2025-03-02T11:00:00.000Z",
      paymentStatus: "pending",
      productName: "Paper",
      quantity: 1,
      totalAmount: 20,
      profitPerUnit: 4,
    },
  ],
  serviceEntries: [
    {
      createdAt: "2025-03-01T13:00:00.000Z",
      serviceName: "Typing",
      quantity: 3,
      totalPrice: 12,
    },
  ],
  expenses: [
    {
      expenseDate: "2025-03-01T15:00:00.000Z",
      category: "internet",
      amount: 4,
    },
    {
      expenseDate: "2025-03-02T15:00:00.000Z",
      category: "supplies",
      amount: 5,
    },
    {
      expenseDate: "2025-03-03T00:00:00.000Z",
      category: "rent",
      amount: 100,
    },
  ],
};

test("Cyber metrics include service records only and honor the report period", () => {
  const metrics = buildCyberMetrics({
    startDate,
    endDate,
    ...records,
  });

  assert.equal(metrics.summary.income, 24.5);
  assert.equal(metrics.summary.expenses, 9);
  assert.equal(metrics.summary.grossProfit, 22);
  assert.equal(metrics.summary.netProfit, 13);
  assert.equal(metrics.summary.transactionCount, 2);
  assert.equal(metrics.summary.externalFees, 2.5);
  assert.equal(metrics.collections.transactions.collected, 12.5);
  assert.equal(metrics.collections.transactions.serviceRevenue, 10);
  assert.equal("productSales" in metrics.collections, false);
  assert.equal("topProducts" in metrics, false);
  assert.equal(metrics.daily.length, 2);
  assert.equal(metrics.daily[0].income, 24.5);
  assert.equal(metrics.daily[0].expenses, 4);
  assert.equal(metrics.daily[0].profit, 18);
  assert.equal(metrics.daily[1].income, 0);
  assert.equal(metrics.daily[1].profit, -5);
  assert.deepEqual(
    metrics.topServices.map((service) => service.name),
    ["Typing", "Printing"],
  );
  assert.equal(metrics.expenseBreakdown.byCategory.length, 2);
});

test("Mixed Cyber reports include only expenses assigned to Cyber", () => {
  const metrics = buildCyberMetrics({
    startDate,
    endDate,
    moduleKey: "cybercafe",
    isMixed: true,
    expenses: [
      {
        expenseDate: "2025-03-01T10:00:00.000Z",
        module: "cybercafe",
        amount: 4,
      },
      {
        expenseDate: "2025-03-01T11:00:00.000Z",
        module: "mtush",
        amount: 10,
      },
      {
        expenseDate: "2025-03-01T12:00:00.000Z",
        amount: 20,
      },
    ],
  });

  assert.equal(metrics.summary.expenses, 4);
  assert.equal(metrics.summary.netProfit, -4);
});

test("Cyber reporting queries service records and expenses by business and date range", async () => {
  const originals = {
    transactionFind: Transaction.find,
    productSaleFind: ProductSale.find,
    serviceEntryFind: ServiceEntry.find,
    expenseFind: Expense.find,
  };
  const queries = {};
  const query = (name, data, canPopulate = false) => (filter) => {
    queries[name] = filter;
    const result = {
      lean: async () => data,
    };
    if (canPopulate) {
      result.populate = () => result;
    }
    return result;
  };

  Transaction.find = query("transactions", records.transactions, true);
  ProductSale.find = () => {
    throw new Error("Cyber reports must not query retail product sales");
  };
  ServiceEntry.find = query("serviceEntries", records.serviceEntries);
  Expense.find = query("expenses", records.expenses);

  try {
    const metrics = await getCyberMetrics("cyber-business", startDate, endDate);
    for (const name of ["transactions", "serviceEntries", "expenses"]) {
      assert.equal(queries[name].business, "cyber-business");
      assert.deepEqual(queries[name].createdAt ?? queries[name].expenseDate, {
        $gte: startDate,
        $lt: endDate,
      });
    }
    assert.equal(metrics.summary.netProfit, 13);

    await getCyberMetrics("mixed-business", startDate, endDate, {
      moduleKey: "cybercafe",
      isMixed: true,
    });
    assert.equal(queries.expenses.business, "mixed-business");
    assert.equal(queries.expenses.module, "cybercafe");
  } finally {
    Transaction.find = originals.transactionFind;
    ProductSale.find = originals.productSaleFind;
    ServiceEntry.find = originals.serviceEntryFind;
    Expense.find = originals.expenseFind;
  }
});
