const express = require("express");

const {
  createService,
  createServiceEntry,
  getServiceEntries,
  getServices,
  updateService,
} = require("../controllers/serviceController");

const { protect } = require("../middleware/authMiddleware");

const { authorizeBusiness } = require("../middleware/businessMiddleware");

const { authorizeRoles } = require("../middleware/roleMiddleware");
const { authorizeModule } = require("../middleware/moduleMiddleware");

const router = express.Router();

// Create a service (owner or manager) - Cyber Café and Kinyozi
router.post(
  "/:businessId/services",
  protect,
  authorizeBusiness,
  authorizeModule(["cybercafe", "kinyozi"]),
  authorizeRoles("owner", "manager"),
  createService
);

// Get active services - Cyber Café and Kinyozi
router.get(
  "/:businessId/services",
  protect,
  authorizeBusiness,
  authorizeModule(["cybercafe", "kinyozi"]),
  getServices
);

// Update a service (owner or manager) - Cyber Café and Kinyozi
router.patch(
  "/:businessId/services/:serviceId",
  protect,
  authorizeBusiness,
  authorizeModule(["cybercafe", "kinyozi"]),
  authorizeRoles("owner", "manager"),
  updateService
);

router.post(
  "/:businessId/service-entries",
  protect,
  authorizeBusiness,
  authorizeModule(["cybercafe", "kinyozi"]),
  authorizeRoles("owner", "manager"),
  createServiceEntry
);

router.get(
  "/:businessId/service-entries",
  protect,
  authorizeBusiness,
  authorizeModule(["cybercafe", "kinyozi"]),
  authorizeRoles("owner", "manager"),
  getServiceEntries
);

module.exports = router;