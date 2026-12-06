const BUSINESS_MODULES = Object.freeze([
  { key: "cybercafe", name: "Cyber Café", description: "Cyber services and service sales", implemented: true },
  { key: "phone_repair", name: "Phone Repair", description: "Repair jobs and customer devices", implemented: true },
  { key: "accessories_shop", name: "Accessories Shop", description: "Accessories stock and sales", implemented: true },
  { key: "retail_shop", name: "Retail Shop", description: "Retail inventory and sales", implemented: false },
  { key: "kinyozi", name: "Kinyozi", description: "Barbershop services and sales", implemented: false },
  { key: "mtush", name: "Mtush", description: "Clothing, shoes, stock and customer balances", implemented: true },
]);

const BUSINESS_MODULE_KEYS = BUSINESS_MODULES.map((module) => module.key);
const IMPLEMENTED_BUSINESS_MODULE_KEYS = BUSINESS_MODULES
  .filter((module) => module.implemented)
  .map((module) => module.key);

const getEnabledBusinessModules = (business) => {
  if (!business) return [];
  if (business.businessType !== "mixed") {
    return BUSINESS_MODULE_KEYS.includes(business.businessType)
      ? [business.businessType]
      : [];
  }

  // A missing field is a legacy record. An explicit empty array means
  // the owner intentionally disabled every module.
  if (!Array.isArray(business.enabledModules)) {
    return ["cybercafe", "phone_repair"];
  }

  return [
    ...new Set(
      business.enabledModules.filter((key) =>
        IMPLEMENTED_BUSINESS_MODULE_KEYS.includes(key),
      ),
    ),
  ];
};

module.exports = {
  BUSINESS_MODULES,
  BUSINESS_MODULE_KEYS,
  IMPLEMENTED_BUSINESS_MODULE_KEYS,
  getEnabledBusinessModules,
};
