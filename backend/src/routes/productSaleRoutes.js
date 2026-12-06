const express = require("express");

const {
  createProductSale,
  getProductSales,
} = require("../controllers/productSaleController");

const { protect } = require("../middleware/authMiddleware");
const { authorizeBusiness } = require("../middleware/businessMiddleware");
const { authorizeRoles } = require("../middleware/roleMiddleware");
const { authorizeModule } = require("../middleware/moduleMiddleware");

const salesModules = ["accessories_shop", "retail_shop", "mtush"];

const router = express.Router();

router.post(
  "/:businessId/product-sales",
  protect,
  authorizeBusiness,
  authorizeModule(salesModules),
  authorizeRoles("owner", "manager", "employee"),
  createProductSale
);

router.get(
  "/:businessId/product-sales",
  protect,
  authorizeBusiness,
  authorizeModule(salesModules),
  authorizeRoles("owner", "manager"),
  getProductSales
);

module.exports = router;
