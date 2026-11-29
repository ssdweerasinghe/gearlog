/// Shared vocabulary (Report 7.3): component keys are used by records, schedules and the catalog.
const componentLabels = <String, String>{
  'engine_oil': 'Engine oil',
  'oil_filter': 'Oil filter',
  'air_filter': 'Air filter',
  'cabin_filter': 'Cabin filter',
  'fuel_filter': 'Fuel filter',
  'spark_plugs': 'Spark plugs',
  'brake_pads': 'Brake pads',
  'brake_fluid': 'Brake fluid',
  'coolant': 'Coolant',
  'transmission_fluid': 'Transmission fluid',
  'tyres': 'Tyres',
  'battery': 'Battery',
  'wiper_blades': 'Wiper blades',
  'timing_belt': 'Timing belt',
  'other': 'Other',
};

/// Rough default costs (LKR) used ONLY when an owner has no history for a component.
/// Always labelled as estimates in the UI; edit to match local prices.
const defaultComponentCostLkr = <String, double>{
  'engine_oil': 12000, 'oil_filter': 2500, 'air_filter': 3500, 'cabin_filter': 3500,
  'fuel_filter': 6000, 'spark_plugs': 14000, 'brake_pads': 22000, 'brake_fluid': 5000,
  'coolant': 7000, 'transmission_fluid': 25000, 'tyres': 90000, 'battery': 35000,
  'wiper_blades': 4500, 'timing_belt': 55000,
};

/// Driving-condition multipliers (Report 9.3, configurable defaults).
const conditionMultipliers = <String, double>{
  'stopAndGo': 0.85,
  'dusty': 0.85,
  'hilly': 0.9,
  'shortTrips': 0.9,
  'towing': 0.8,
};

const conditionLabels = <String, String>{
  'stopAndGo': 'Stop-and-go traffic',
  'dusty': 'Dusty roads',
  'hilly': 'Hilly terrain',
  'shortTrips': 'Mostly short trips',
  'towing': 'Towing / heavy loads',
};

const fuelTypes = ['Petrol', 'Diesel', 'Hybrid', 'Electric', 'LPG'];
const recordTypes = ['service', 'repair', 'fuel', 'insurance', 'other'];
const documentTypes = ['Insurance', 'Driving licence', 'Revenue licence', 'Emission test'];

const aiDisclaimer =
    "Decision support, not a substitute for a qualified mechanic or the manufacturer's manual.";
const estimateLabel = 'Estimate';

/// Default service intervals (copied into each vehicle's planner when it is added).
class CatalogComponent {
  const CatalogComponent(this.key, this.km, this.months);
  final String key;
  final double km;
  final double months;
}

const catalogComponents = <CatalogComponent>[
  CatalogComponent('engine_oil', 10000, 12),
  CatalogComponent('oil_filter', 10000, 12),
  CatalogComponent('air_filter', 20000, 24),
  CatalogComponent('cabin_filter', 15000, 12),
  CatalogComponent('fuel_filter', 30000, 36),
  CatalogComponent('spark_plugs', 40000, 48),
  CatalogComponent('brake_pads', 40000, 36),
  CatalogComponent('brake_fluid', 40000, 24),
  CatalogComponent('coolant', 60000, 36),
  CatalogComponent('transmission_fluid', 60000, 48),
  CatalogComponent('tyres', 50000, 60),
  CatalogComponent('battery', 80000, 36),
  CatalogComponent('wiper_blades', 20000, 12),
  CatalogComponent('timing_belt', 100000, 60),
];
