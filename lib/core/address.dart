/// "123 Main St, Springfield, IL" from the parts a geocoder returns. Returns
/// null when there is nothing usable.
String? formatAddress({
  String? streetNumber,
  String? street,
  String? locality,
  String? state,
}) {
  String? clean(String? s) {
    final t = s?.trim();
    return (t == null || t.isEmpty) ? null : t;
  }

  final number = clean(streetNumber);
  final road = clean(street);
  final first = road == null
      ? null
      : (number != null && !road.startsWith(number) ? '$number $road' : road);
  final parts = [
    first,
    clean(locality),
    clean(state),
  ].whereType<String>().toList();
  return parts.isEmpty ? null : parts.join(', ');
}
