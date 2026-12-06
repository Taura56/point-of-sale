const test = require("node:test");
const assert = require("node:assert/strict");

const {
  createService,
} = require("../src/controllers/serviceController");
const {
  createTransaction,
} = require("../src/controllers/transactionController");
const Service = require("../src/models/Service");
const Transaction = require("../src/models/Transaction");

const response = () => {
  const result = {};
  return {
    result,
    status(code) {
      result.statusCode = code;
      return this;
    },
    json(body) {
      result.body = body;
      return this;
    },
  };
};

test("Cyber service creation trims names and saves category and unit price", async () => {
  const originalCreate = Service.create;
  let created;
  Service.create = async (value) => {
    created = value;
    return value;
  };
  const res = response();

  try {
    await createService(
      {
        body: {
          name: "  Printing  ",
          category: "printing",
          serviceFee: "4.5",
        },
        business: { _id: "cyber-business" },
        user: { _id: "user-1" },
      },
      res,
    );
    assert.equal(res.result.statusCode, 201);
    assert.equal(created.name, "Printing");
    assert.equal(created.business, "cyber-business");
    assert.equal(created.serviceFee, 4.5);
  } finally {
    Service.create = originalCreate;
  }
});

test("Cyber service creation rejects blank names and invalid categories", async () => {
  const originalCreate = Service.create;
  Service.create = async () => {
    throw new Error("Service.create should not be called");
  };
  try {
    const blankNameResponse = response();
    await createService(
      {
        body: { name: "   ", serviceFee: 10 },
        business: { _id: "cyber-business" },
        user: { _id: "user-1" },
      },
      blankNameResponse,
    );
    assert.equal(blankNameResponse.result.statusCode, 400);

    const invalidCategoryResponse = response();
    await createService(
      {
        body: {
          name: "Custom service",
          category: "invalid",
          serviceFee: 10,
        },
        business: { _id: "cyber-business" },
        user: { _id: "user-1" },
      },
      invalidCategoryResponse,
    );
    assert.equal(invalidCategoryResponse.result.statusCode, 400);

    const invalidPriceResponse = response();
    await createService(
      {
        body: { name: "Scanning", category: "scanning", serviceFee: " " },
        business: { _id: "cyber-business" },
        user: { _id: "user-1" },
      },
      invalidPriceResponse,
    );
    assert.equal(invalidPriceResponse.result.statusCode, 400);
  } finally {
    Service.create = originalCreate;
  }
});

test("Cyber transaction total is calculated from the saved service price", async () => {
  const originals = {
    serviceFindOne: Service.findOne,
    transactionCreate: Transaction.create,
  };
  let savedTransaction;
  const serviceId = "507f1f77bcf86cd799439011";
  Service.findOne = async (filter) => {
    assert.deepEqual(filter, {
      _id: serviceId,
      business: "cyber-business",
      isActive: true,
    });
    return {
      _id: serviceId,
      serviceFee: 10,
    };
  };
  Transaction.create = async (value) => {
    savedTransaction = value;
    return value;
  };
  const res = response();

  try {
    await createTransaction(
      {
        body: {
          serviceId,
          quantity: 3,
          externalFee: 5,
          paymentMethod: "mpesa",
          paymentStatus: "paid",
        },
        business: { _id: "cyber-business" },
        user: { _id: "user-1" },
      },
      res,
    );
    assert.equal(res.result.statusCode, 201);
    assert.equal(savedTransaction.totalAmount, 35);
    assert.deepEqual(res.result.body.data.calculation, {
      serviceTotal: 30,
      externalFee: 5,
      totalAmount: 35,
    });
  } finally {
    Service.findOne = originals.serviceFindOne;
    Transaction.create = originals.transactionCreate;
  }
});

test("Cyber transactions reject invalid quantities and payment methods", async () => {
  const originalFindOne = Service.findOne;
  let serviceLookupCount = 0;
  Service.findOne = async () => {
    serviceLookupCount += 1;
    return { serviceFee: 10 };
  };
  try {
    const invalidQuantityResponse = response();
    await createTransaction(
      {
        body: {
          serviceId: "507f1f77bcf86cd799439011",
          quantity: 1.5,
        },
        business: { _id: "cyber-business" },
        user: { _id: "user-1" },
      },
      invalidQuantityResponse,
    );
    assert.equal(invalidQuantityResponse.result.statusCode, 400);

    const invalidMethodResponse = response();
    await createTransaction(
      {
        body: {
          serviceId: "507f1f77bcf86cd799439011",
          quantity: 1,
          paymentMethod: "invalid",
        },
        business: { _id: "cyber-business" },
        user: { _id: "user-1" },
      },
      invalidMethodResponse,
    );
    assert.equal(invalidMethodResponse.result.statusCode, 400);
    assert.equal(serviceLookupCount, 0);
  } finally {
    Service.findOne = originalFindOne;
  }
});
