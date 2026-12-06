const test = require("node:test");
const assert = require("node:assert/strict");

const {
  buildCombinedSummary,
  getAccessoriesSummary,
  getBusinessSummary,
} = require("../src/controllers/dashboardSummaryController");
const Expense = require("../src/models/Expense");
const ProductSale = require("../src/models/ProductSale");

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

test("Combined dashboard adds module income and counts shared expenses once", () => {
  const summary = buildCombinedSummary({
    enabledModules: ["cybercafe", "accessories_shop", "mtush"],
    moduleMetrics: {
      cybercafe: { income: 1000, grossProfit: 200, transactionCount: 3 },
      accessories_shop: {
        income: 300,
        grossProfit: 200,
        transactionCount: 4,
      },
      mtush: { income: 500, grossProfit: 250, transactionCount: 2 },
      phone_repair: { income: 900, grossProfit: 900, transactionCount: 8 },
    },
    expenses: [
      { module: "cybercafe", amount: 20 },
      { module: "accessories_shop", amount: 15 },
      { module: "mtush", amount: 30 },
      { module: null, amount: 10 },
      { amount: 5 },
      { module: "phone_repair", amount: 100 },
    ],
  });

  assert.deepEqual(summary.combined, {
    income: 1800,
    sales: 1800,
    expenses: 80,
    sharedExpenses: 15,
    profit: 570,
    transactionCount: 9,
  });
  assert.deepEqual(
    summary.businesses.map(({ key, income, expenses, profit, transactionCount }) => ({
      key,
      income,
      expenses,
      profit,
      transactionCount,
    })),
    [
      {
        key: "cybercafe",
        income: 1000,
        expenses: 20,
        profit: 180,
        transactionCount: 3,
      },
      {
        key: "accessories_shop",
        income: 300,
        expenses: 15,
        profit: 185,
        transactionCount: 4,
      },
      {
        key: "mtush",
        income: 500,
        expenses: 30,
        profit: 220,
        transactionCount: 2,
      },
    ],
  );
});

test("Combined dashboard returns seven daily summaries for weekly graphs", async () => {
  const originalFind = Expense.find;
  let expenseQueries = 0;
  Expense.find = () => ({
    lean: async () => {
      expenseQueries += 1;
      return [];
    },
  });

  try {
    const boundaries = Array.from({ length: 8 }, (_, index) =>
      new Date(Date.UTC(2025, 0, 5 + index)).toISOString(),
    );
    const response = makeResponse();
    await getBusinessSummary(
      {
        business: { _id: "business-1", businessType: "other" },
        query: {
          startDate: boundaries[0],
          endDate: boundaries[7],
          includeDaily: "true",
          weekBoundaries: JSON.stringify(boundaries),
        },
      },
      response,
    );

    assert.equal(response.statusCode, 200);
    assert.equal(response.body.data.daily.length, 7);
    assert.equal(response.body.data.daily[0].date, boundaries[0]);
    assert.equal(response.body.data.daily[6].date, boundaries[6]);
    assert.equal(expenseQueries, 8);
  } finally {
    Expense.find = originalFind;
  }
});

test("Accessories summary includes accessory sales without counting Mtush sales", async () => {
  const originalProductSaleFind = ProductSale.find;
  ProductSale.find = () => ({
    select() {
      return this;
    },
    populate() {
      return this;
    },
    lean: async () => [
      {
        item: { category: "phone_accessory", costPrice: 10 },
        quantity: 2,
        totalAmount: 30,
        profitPerUnit: 5,
      },
      {
        item: { category: "mens_clothing", costPrice: 20 },
        quantity: 1,
        totalAmount: 50,
        profitPerUnit: 30,
      },
    ],
  });

  try {
    const summary = await getAccessoriesSummary(
      "accessories-business",
      new Date("2025-01-01T00:00:00.000Z"),
      new Date("2025-01-02T00:00:00.000Z"),
      { isMixed: true },
    );

    assert.deepEqual(summary, {
      income: 30,
      grossProfit: 10,
      transactionCount: 1,
    });
  } finally {
    ProductSale.find = originalProductSaleFind;
  }
});
