const express = require("express");

const {
  recordStockMovement,
  getStockMovements,
} = require("../controllers/stockMovementController");


const { protect } = require("../middleware/authMiddleware");
const {
  authorizeBusiness,
} = require("../middleware/businessMiddleware");
const {
  authorizeRoles,
} = require("../middleware/roleMiddleware");
const { authorizeModule } = require("../middleware/moduleMiddleware");

const inventoryModules = ["accessories_shop", "retail_shop", "mtush"];

const router = express.Router();

// Record stock received or stock issued
router.post(
  "/:businessId/stock-movements",
  protect,
  authorizeBusiness,
  authorizeModule(inventoryModules),
  authorizeRoles("owner", "manager", "employee"),
  recordStockMovement
);
// Retrieve stock movement history
router.get(
  "/:businessId/stock-movements",
  protect,
  authorizeBusiness,
  authorizeModule(inventoryModules),
  authorizeRoles("owner", "manager"),
  getStockMovements
);

module.exports = router;