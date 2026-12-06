const test = require("node:test");
const assert = require("node:assert/strict");

const Expense = require("../src/models/Expense");
const InventoryItem = require("../src/models/InventoryItem");
const MtushInstallmentOrder = require("../src/models/MtushInstallmentOrder");
const MtushPurchase = require("../src/models/MtushPurchase");
const ProductSale = require("../src/models/ProductSale");
const StockMovement = require("../src/models/StockMovement");
const { getReports } = require("../src/mtush/controllers/mtushController");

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

const makeQuery = () => ({
  select() {
    return this;
  },
  populate() {
    return this;
  },
  then(resolve, reject) {
    return Promise.resolve([]).then(resolve, reject);
  },
});

test("Mixed Mtush reports are enabled only when the Mtush module is active", async () => {
  const models = [
    Expense,
    InventoryItem,
    MtushInstallmentOrder,
    MtushPurchase,
    ProductSale,
    StockMovement,
  ];
  const originalFinds = models.map((model) => model.find);
  let expenseFilter;
  Expense.find = (filter) => {
    expenseFilter = filter;
    return makeQuery();
  };
  for (const model of models) {
    if (model !== Expense) model.find = () => makeQuery();
  }

  try {
    const response = makeResponse();
    await getReports(
      {
        business: {
          _id: "business-1",
          businessType: "mixed",
          enabledModules: ["mtush", "phone_repair"],
        },
        query: {},
      },
      response,
    );

    assert.equal(response.statusCode, 200);
    assert.equal(expenseFilter.module, "mtush");
    assert.ok(response.body.metrics.daily);

    const disabledResponse = makeResponse();
    await getReports(
      {
        business: {
          _id: "business-2",
          businessType: "mixed",
          enabledModules: ["phone_repair"],
        },
        query: {},
      },
      disabledResponse,
    );
    assert.equal(disabledResponse.statusCode, 403);
  } finally {
    models.forEach((model, index) => {
      model.find = originalFinds[index];
    });
  }
});
