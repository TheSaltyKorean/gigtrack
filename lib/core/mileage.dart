const double metersPerMile = 1609.344;

/// IRS standard business mileage rate in cents per mile. Editable in settings;
/// update this default each January (2026: 72.5 cents).
const double defaultMileageRateCents = 72.5;

double metersToMiles(double meters) => meters / metersPerMile;

/// Estimated deduction in whole cents for [meters] driven at [centsPerMile].
int deductionCents(double meters, double centsPerMile) =>
    (metersToMiles(meters) * centsPerMile).round();
