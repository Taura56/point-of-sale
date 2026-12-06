const test = require("node:test");
const assert = require("node:assert/strict");

const {
  getDashboardDisplays,
  updateDashboardDisplays,
} = require("../src/controllers/dashboardController");

const makeResponse = () => ({
  statusCode: null,
  body: null,
  status(code) {
    this.statusCode = code;
    return this;
  },
  json(body) {
    this.body = body;
    return this;
  },
});

const repairBusiness = { _id: "repair-business", businessType: "phone_repair" };
const mixedBusiness = { _id: "mixed-business", businessType: "mixed" };

test("Phone Repair dashboard defaults expose only repair displays", async () => {
  const response = makeResponse();

  await getDashboardDisplays(
    {
      business: repairBusiness,
      user: { dashboardDisplayPreferences: [] },
    },
    response,
  );

  assert.equal(response.statusCode, 200);
  assert.deepEqual(response.body.data.displays, [
    "repairDailyMoney",
    "repairWeeklyTithe",
    "repairDailyExpenses",
    "repairWeeklyGraph",
  ]);
});

test("Mtush dashboard display defaults remain unchanged", async () => {
  const response = makeResponse();

  await getDashboardDisplays(
    {
      business: { _id: "mtush-business", businessType: "mtush" },
      user: { dashboardDisplayPreferences: [] },
    },
    response,
  );

  assert.deepEqual(response.body.data.displays, [
    "mtushDailySales",
    "mtushInventoryValue",
    "mtushReservedStock",
    "mtushOutstandingBalances",
    "mtushWeeklyTithe",
    "mtushWeeklyOperatingProfit",
  ]);
});

test("Mixed dashboard defaults expose combined metrics and the module graph", async () => {
  const response = makeResponse();

  await getDashboardDisplays(
    {
      business: mixedBusiness,
      user: { dashboardDisplayPreferences: [] },
    },
    response,
  );

  assert.deepEqual(response.body.data.displays, [
    "mixedDailyIncome",
    "mixedDailyExpenses",
    "mixedDailyProfit",
    "mixedDailyTransactions",
    "mixedBusinessPerformance",
    "mixedWeeklyGraph",
  ]);
});

test("Mixed dashboard saves only valid mixed display preferences", async () => {
  const response = makeResponse();
  let saved = false;
  const user = {
    dashboardDisplayPreferences: [],
    async save() {
      saved = true;
    },
  };
  const displays = ["mixedDailyIncome", "mixedWeeklyGraph"];

  await updateDashboardDisplays(
    {
      business: mixedBusiness,
      user,
      body: { displays },
    },
    response,
  );

  assert.equal(response.statusCode, 200);
  assert.deepEqual(response.body.data.displays, displays);
  assert.deepEqual(user.dashboardDisplayPreferences, [
    { business: mixedBusiness._id, displays },
  ]);
  assert.equal(saved, true);
});

test("Phone Repair dashboard maps legacy generic preferences", async () => {
  const response = makeResponse();

  await getDashboardDisplays(
    {
      business: repairBusiness,
      user: {
        dashboardDisplayPreferences: [
          {
            business: "repair-business",
            displays: [
              "dailyTotalMoney",
              "weeklyOperatingProfit",
              "weeklyTithe",
              "dailyExpenses",
              "lowStockItems",
            ],
          },
        ],
      },
    },
    response,
  );

  assert.deepEqual(response.body.data.displays, [
    "repairDailyMoney",
    "repairWeeklyGraph",
    "repairWeeklyTithe",
    "repairDailyExpenses",
  ]);
});

test("Phone Repair dashboard saves the user's selected displays", async () => {
  const response = makeResponse();
  let saved = false;
  const user = {
    dashboardDisplayPreferences: [],
    async save() {
      saved = true;
    },
  };
  const displays = ["repairDailyMoney", "repairWeeklyGraph"];

  await updateDashboardDisplays(
    {
      business: repairBusiness,
      user,
      body: { displays: [...displays, displays[0]] },
    },
    response,
  );

  assert.equal(response.statusCode, 200);
  assert.deepEqual(response.body.data.displays, displays);
  assert.deepEqual(user.dashboardDisplayPreferences, [
    { business: repairBusiness._id, displays },
  ]);
  assert.equal(saved, true);
});

test("Phone Repair dashboard updates reject other module displays", async () => {
  const response = makeResponse();
  let saved = false;
  const user = {
    dashboardDisplayPreferences: [],
    async save() {
      saved = true;
    },
  };

  await updateDashboardDisplays(
    {
      business: repairBusiness,
      user,
      body: { displays: ["repairDailyMoney", "mtushDailySales"] },
    },
    response,
  );

  assert.equal(response.statusCode, 400);
  assert.equal(response.body.success, false);
  assert.equal(saved, false);
});
