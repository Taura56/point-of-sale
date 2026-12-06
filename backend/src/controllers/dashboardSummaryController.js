const ProductSale = require("../models/ProductSale");
const MtushInstallmentOrder = require("../models/MtushInstallmentOrder");
const Expense = require("../models/Expense");
const { getEnabledBusinessModules } = require("../constants/businessModules");
const { getCyberMetrics } = require("../cyber/services/cyberReportingService");
const { getRepairMetrics } = require("../repair/services/repairReportingService");

const moduleLabelMap = {
  cybercafe: "Cyber Café",
  phone_repair: "Phone Repair",
  accessories_shop: "Accessories Shop",
  mtush: "Mtush",
};

const mtushProductCategories = new Set([
  "mens_clothing",
  "womens_clothing",
  "unisex_clothing",
  "mens_shoes",
  "womens_shoes",
]);

const rounded = (value) => Math.round((value + Number.EPSILON) * 100) / 100;
const amount = (value) => {
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : 0;
};

const isMtushProduct = (item) =>
  mtushProductCategories.has(item?.category) ||
  (item?.category === "other" &&
    (item.gender != null || item.productType != null));

const getProductSalesForRange = async (businessId, startDate, endDate) =>
  ProductSale.find({
    business: businessId,
    paymentStatus: "paid",
    createdAt: { $gte: startDate, $lt: endDate },
  })
    .select("quantity totalAmount profitPerUnit item")
    .populate("item", "costPrice category gender productType")
    .lean();

const summarizeProductSales = (sales) => ({
  income: rounded(
    sales.reduce((total, sale) => total + amount(sale.totalAmount), 0),
  ),
  grossProfit: rounded(
    sales.reduce((total, sale) => {
      const quantity = amount(sale.quantity);
      const unitCost = Number.isFinite(sale.profitPerUnit)
        ? amount(sale.totalAmount) / quantity - sale.profitPerUnit
        : amount(sale.item?.costPrice);
      return total + amount(sale.totalAmount) - quantity * unitCost;
    }, 0),
  ),
  transactionCount: sales.length,
});

const parseDateRange = (query) => {
  if (query.startDate === undefined && query.endDate === undefined) {
    const startDate = new Date();
    startDate.setHours(0, 0, 0, 0);
    const endDate = new Date(startDate);
    endDate.setDate(endDate.getDate() + 1);
    return { startDate, endDate };
  }

  if (typeof query.startDate !== "string" || typeof query.endDate !== "string") {
    return null;
  }

  const startDate = new Date(query.startDate);
  const endDate = new Date(query.endDate);
  const range = endDate.getTime() - startDate.getTime();
  if (
    !Number.isFinite(startDate.getTime()) ||
    !Number.isFinite(endDate.getTime()) ||
    range <= 0 ||
    range > 366 * 24 * 60 * 60 * 1000
  ) {
    return null;
  }
  return { startDate, endDate };
};

const getMtushSummary = async (
  businessId,
  startDate,
  endDate,
  { isMixed = false } = {},
) => {
  const dateRange = { $gte: startDate, $lt: endDate };
  const [sales, orders] = await Promise.all([
    getProductSalesForRange(businessId, startDate, endDate),
    MtushInstallmentOrder.find({
      business: businessId,
      status: { $ne: "cancelled" },
      createdAt: dateRange,
    })
      .select("items totalAmount")
      .lean(),
  ]);

  const salesMetrics = summarizeProductSales(
    isMixed ? sales.filter((sale) => isMtushProduct(sale.item)) : sales,
  );
  const orderIncome = orders.reduce(
    (total, order) => total + amount(order.totalAmount),
    0,
  );
  const orderProfit = orders.reduce((total, order) => {
    const cost = (order.items || []).reduce(
      (itemTotal, item) =>
        itemTotal + amount(item.quantity) * amount(item.unitCost),
      0,
    );
    return total + amount(order.totalAmount) - cost;
  }, 0);

  return {
    income: rounded(salesMetrics.income + orderIncome),
    grossProfit: rounded(salesMetrics.grossProfit + orderProfit),
    transactionCount: salesMetrics.transactionCount + orders.length,
  };
};

const getAccessoriesSummary = async (
  businessId,
  startDate,
  endDate,
  { isMixed = false } = {},
) => {
  const sales = await getProductSalesForRange(businessId, startDate, endDate);
  return summarizeProductSales(
    isMixed
      ? sales.filter((sale) => sale.item && !isMtushProduct(sale.item))
      : sales,
  );
};

const buildCombinedSummary = ({ enabledModules, moduleMetrics, expenses }) => {
  const includedExpenses = expenses.filter(
    (expense) => !expense.module || enabledModules.includes(expense.module),
  );
  const sharedExpenses = includedExpenses
    .filter((expense) => !expense.module)
    .reduce((total, expense) => total + amount(expense.amount), 0);
  const totalExpenses = includedExpenses.reduce(
    (total, expense) => total + amount(expense.amount),
    0,
  );

  const businesses = enabledModules.map((key) => {
    const metrics = moduleMetrics[key] || {};
    const moduleExpenses = includedExpenses
      .filter((expense) => expense.module === key)
      .reduce((total, expense) => total + amount(expense.amount), 0);
    const income = amount(metrics.income);
    const grossProfit = amount(metrics.grossProfit);
    const transactionCount = amount(metrics.transactionCount);

    return {
      key,
      name: moduleLabelMap[key] || key,
      income: rounded(income),
      sales: rounded(income),
      expenses: rounded(moduleExpenses),
      profit: rounded(grossProfit - moduleExpenses),
      transactionCount,
    };
  });
  const totalIncome = businesses.reduce(
    (total, business) => total + business.income,
    0,
  );
  const totalGrossProfit = enabledModules.reduce(
    (total, moduleKey) =>
      total + amount(moduleMetrics[moduleKey]?.grossProfit),
    0,
  );
  const transactionCount = businesses.reduce(
    (total, business) => total + business.transactionCount,
    0,
  );

  return {
    combined: {
      income: rounded(totalIncome),
      sales: rounded(totalIncome),
      expenses: rounded(totalExpenses),
      sharedExpenses: rounded(sharedExpenses),
      profit: rounded(totalGrossProfit - totalExpenses),
      transactionCount,
    },
    businesses,
  };
};

const getBusinessSummaryForRange = async (
  business,
  enabledModules,
  startDate,
  endDate,
) => {
  const businessId = business._id;
  const expenses = await Expense.find({
    business: businessId,
    expenseDate: { $gte: startDate, $lt: endDate },
  }).lean();
  const moduleMetrics = {};

  await Promise.all(
    enabledModules.map(async (moduleKey) => {
      if (moduleKey === "cybercafe") {
        const metrics = await getCyberMetrics(
          businessId,
          startDate,
          endDate,
          { moduleKey, isMixed: business.businessType === "mixed" },
        );
        moduleMetrics[moduleKey] = {
          income: metrics.summary.income,
          grossProfit: metrics.summary.grossProfit,
          transactionCount: metrics.summary.transactionCount,
        };
        return;
      }

      if (moduleKey === "phone_repair") {
        const metrics = await getRepairMetrics(
          businessId,
          startDate,
          endDate,
          { moduleKey, isMixed: business.businessType === "mixed" },
        );
        moduleMetrics[moduleKey] = {
          income: metrics.jobs.repairCharges,
          grossProfit: metrics.profit.net + metrics.expenses.total,
          transactionCount: metrics.jobs.count,
        };
        return;
      }

      if (moduleKey === "mtush") {
        moduleMetrics[moduleKey] = await getMtushSummary(
          businessId,
          startDate,
          endDate,
          { isMixed: business.businessType === "mixed" },
        );
        return;
      }

      if (moduleKey === "accessories_shop") {
        moduleMetrics[moduleKey] = await getAccessoriesSummary(
          businessId,
          startDate,
          endDate,
          { isMixed: business.businessType === "mixed" },
        );
      }
    }),
  );

  return buildCombinedSummary({
    enabledModules,
    moduleMetrics,
    expenses,
  });
};

const getBusinessSummary = async (req, res) => {
  const dateRange = parseDateRange(req.query);
  if (!dateRange) {
    return res.status(400).json({
      success: false,
      message: "A valid startDate and endDate range is required",
    });
  }

  try {
    const business = req.business;
    const enabledModules = getEnabledBusinessModules(business);
    if (business.businessType === "mixed" && enabledModules.length < 2) {
      return res.status(409).json({
        success: false,
        message: "Mixed businesses must have at least two enabled modules.",
      });
    }

    const { startDate, endDate } = dateRange;
    const includeDaily = req.query.includeDaily === "true";
    let dailyBoundaries;
    if (includeDaily) {
      let rawBoundaries;
      try {
        rawBoundaries = JSON.parse(req.query.weekBoundaries);
      } catch {
        rawBoundaries = null;
      }

      if (
        !Array.isArray(rawBoundaries) ||
        rawBoundaries.length !== 8 ||
        rawBoundaries.some((boundary) => typeof boundary !== "string")
      ) {
        return res.status(400).json({
          success: false,
          message: "A valid Sunday-to-Saturday date range is required.",
        });
      }

      dailyBoundaries = rawBoundaries.map((boundary) => new Date(boundary));
      if (
        dailyBoundaries.some(
          (boundary, index) =>
            !Number.isFinite(boundary.getTime()) ||
            (index > 0 &&
              (boundary <= dailyBoundaries[index - 1] ||
                boundary.getTime() - dailyBoundaries[index - 1].getTime() >
                  26 * 60 * 60 * 1000)),
        ) ||
        dailyBoundaries[0].getTime() !== startDate.getTime() ||
        dailyBoundaries[7].getTime() !== endDate.getTime()
      ) {
        return res.status(400).json({
          success: false,
          message: "A valid Sunday-to-Saturday date range is required.",
        });
      }
    }

    const [summary, daily] = await Promise.all([
      getBusinessSummaryForRange(
        business,
        enabledModules,
        startDate,
        endDate,
      ),
      includeDaily
        ? Promise.all(
            Array.from({ length: 7 }, async (_, index) => {
            const dayStart = dailyBoundaries[index];
            const dayEnd = dailyBoundaries[index + 1];
              const daySummary = await getBusinessSummaryForRange(
                business,
                enabledModules,
                dayStart,
                dayEnd,
              );
              return {
                date: dayStart.toISOString(),
                ...daySummary.combined,
              };
            }),
          )
        : Promise.resolve(undefined),
    ]);

    return res.status(200).json({
      success: true,
      data: {
        businessType: business.businessType,
        enabledModules,
        period: {
          startDate: startDate.toISOString(),
          endDate: endDate.toISOString(),
        },
        ...summary,
        ...(daily ? { daily } : {}),
      },
    });
  } catch (error) {
    console.error("Get business summary error:", error);
    return res.status(500).json({
      success: false,
      message: "Failed to retrieve business summary",
    });
  }
};

module.exports = {
  buildCombinedSummary,
  getAccessoriesSummary,
  getBusinessSummary,
};
