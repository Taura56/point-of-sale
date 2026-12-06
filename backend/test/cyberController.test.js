const test = require("node:test");
const assert = require("node:assert/strict");

const {
  getCyberDashboardDisplays,
  getCyberReports,
  updateCyberDashboardDisplays,
} = require("../src/cyber/controllers/cyberController");

const responseRecorder = () => {
  const response = {
    statusCode: 200,
    body: null,
    status(code) {
      this.statusCode = code;
      return this;
    },
    json(body) {
      this.body = body;
      return this;
    },
  };
  return response;
};

test("Cyber dashboard defaults include the weekly tithe display", () => {
  const response = responseRecorder();
  getCyberDashboardDisplays(
    {
      business: { _id: "cyber-business", businessType: "cybercafe" },
      user: { dashboardDisplayPreferences: [] },
    },
    response,
  );

  assert.equal(response.body.data.displays.includes("cyberWeeklyTithe"), true);
});

test("Cyber dashboard accepts the weekly tithe display preference", async () => {
  const response = responseRecorder();
  const user = {
    dashboardDisplayPreferences: [],
    async save() {},
  };
  await updateCyberDashboardDisplays(
    {
      business: { _id: "cyber-business", businessType: "cybercafe" },
      user,
      body: { displays: ["cyberWeeklyTithe"] },
    },
    response,
  );

  assert.equal(response.statusCode, 200);
  assert.deepEqual(response.body.data.displays, ["cyberWeeklyTithe"]);
});

test("Cyber dashboard is available to mixed businesses with Cyber enabled", () => {
  const response = responseRecorder();
  getCyberDashboardDisplays(
    {
      business: {
        _id: "mixed-business",
        businessType: "mixed",
        enabledModules: ["cybercafe", "phone_repair"],
      },
      user: { dashboardDisplayPreferences: [] },
    },
    response,
  );

  assert.equal(response.statusCode, 200);
  assert.equal(response.body.data.displays.includes("cyberWeeklyTithe"), true);
});

test("Cyber reports reject mixed businesses without Cyber enabled", async () => {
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

  await getCyberReports(
    {
      business: {
        businessType: "mixed",
        enabledModules: ["phone_repair", "mtush"],
      },
      query: {
        startDate: "2025-03-01T00:00:00.000Z",
        endDate: "2025-03-02T00:00:00.000Z",
      },
    },
    response,
  );

  assert.equal(statusCode, 403);
  assert.equal(responseBody.success, false);
});

test("Cyber reports reject invalid periods", async () => {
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

  await getCyberReports(
    { business: { businessType: "cybercafe" }, query: {} },
    response,
  );

  assert.equal(statusCode, 400);
  assert.equal(responseBody.success, false);
});
