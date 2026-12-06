const test = require("node:test");
const assert = require("node:assert/strict");
const mongoose = require("mongoose");

const Business = require("../src/models/Business");
const { register } = require("../src/controllers/authController");
const {
  updateBusinessModules,
} = require("../src/controllers/businessModuleController");
const { getEnabledBusinessModules } = require("../src/constants/businessModules");
const { authorizeModule } = require("../src/middleware/moduleMiddleware");
const Expense = require("../src/models/Expense");
const { createExpense } = require("../src/controllers/expenseController");

const responseRecorder = () => ({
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
});

test("Mixed businesses require two implemented modules without affecting standalone types", async () => {
  const owner = new mongoose.Types.ObjectId();
  const oneModule = new Business({
    name: "One module",
    owner,
    businessType: "mixed",
    enabledModules: ["cybercafe"],
  });
  const comingSoon = new Business({
    name: "Coming soon",
    owner,
    businessType: "mixed",
    enabledModules: ["cybercafe", "retail_shop"],
  });
  const valid = new Business({
    name: "Valid mix",
    owner,
    businessType: "mixed",
    enabledModules: ["cybercafe", "mtush"],
  });
  const standalone = new Business({
    name: "Standalone",
    owner,
    businessType: "mtush",
    enabledModules: ["mtush"],
  });
  const accessories = new Business({
    name: "Accessories",
    owner,
    businessType: "accessories_shop",
    enabledModules: ["accessories_shop"],
  });

  await assert.rejects(oneModule.validate(), /Mixed businesses require/);
  await assert.rejects(comingSoon.validate(), /Mixed businesses require/);
  await valid.validate();
  await standalone.validate();
  await accessories.validate();
  assert.deepEqual(
    getEnabledBusinessModules(accessories),
    ["accessories_shop"],
  );
});

test("Registration rejects a Mixed business with fewer than two modules", async () => {
  const response = responseRecorder();
  await register(
    {
      body: {
        fullName: "Owner",
        email: "owner@example.com",
        password: "password123",
        businessName: "Mixed business",
        businessType: "mixed",
        enabledModules: ["cybercafe"],
      },
    },
    response,
  );

  assert.equal(response.statusCode, 400);
  assert.match(response.body.message, /at least two/i);
});

test("Module configuration refuses fewer than two and future modules", async () => {
  const response = responseRecorder();
  let saveCount = 0;
  const req = {
    business: {
      businessType: "mixed",
      enabledModules: ["cybercafe", "mtush"],
      async save() {
        saveCount += 1;
      },
    },
    body: { enabledModules: ["cybercafe"] },
  };

  await updateBusinessModules(req, response);
  assert.equal(response.statusCode, 400);
  assert.equal(saveCount, 0);

  response.statusCode = 200;
  req.body.enabledModules = ["cybercafe", "retail_shop"];
  await updateBusinessModules(req, response);
  assert.equal(response.statusCode, 400);
  assert.equal(saveCount, 0);

  response.statusCode = 200;
  req.body.enabledModules = ["cybercafe", "mtush"];
  await updateBusinessModules(req, response);
  assert.equal(response.statusCode, 200);
  assert.deepEqual(response.body.data.enabledModules, ["cybercafe", "mtush"]);
  assert.equal(saveCount, 1);

  response.statusCode = 200;
  req.body.enabledModules = ["cybercafe", "accessories_shop"];
  await updateBusinessModules(req, response);
  assert.equal(response.statusCode, 200);
  assert.deepEqual(response.body.data.enabledModules, [
    "cybercafe",
    "accessories_shop",
  ]);
  assert.equal(saveCount, 2);
});

test("Mixed module access follows the saved enabledModules", () => {
  const response = responseRecorder();
  const next = () => {
    throw new Error("Disabled module access should not continue");
  };
  authorizeModule("cybercafe")(
    {
      business: {
        businessType: "mixed",
        enabledModules: ["phone_repair", "mtush"],
      },
    },
    response,
    next,
  );

  assert.equal(response.statusCode, 403);
  assert.deepEqual(
    getEnabledBusinessModules({
      businessType: "mixed",
      enabledModules: ["phone_repair", "retail_shop", "mtush"],
    }),
    ["phone_repair", "mtush"],
  );
  assert.deepEqual(
    getEnabledBusinessModules({ businessType: "mtush" }),
    ["mtush"],
  );
});

test("Expenses preserve enabled module attribution and reject disabled modules", async () => {
  const originalCreate = Expense.create;
  const created = [];
  Expense.create = async (data) => {
    created.push(data);
    return data;
  };
  try {
    const response = responseRecorder();
    await createExpense(
      {
        business: {
          _id: "mixed-business",
          businessType: "mixed",
          enabledModules: ["cybercafe", "mtush"],
        },
        user: { _id: "owner" },
        body: {
          title: "Stock delivery",
          amount: 25,
          module: "mtush",
        },
      },
      response,
    );

    assert.equal(response.statusCode, 201);
    assert.equal(created[0].module, "mtush");

    const deniedResponse = responseRecorder();
    await createExpense(
      {
        business: {
          _id: "mixed-business",
          businessType: "mixed",
          enabledModules: ["cybercafe", "mtush"],
        },
        user: { _id: "owner" },
        body: {
          title: "Repair parts",
          amount: 10,
          module: "phone_repair",
        },
      },
      deniedResponse,
    );

    assert.equal(deniedResponse.statusCode, 403);
    assert.equal(created.length, 1);
  } finally {
    Expense.create = originalCreate;
  }
});
