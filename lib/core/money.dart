/// "$1,234.50" for 123450 cents.
String formatCents(int cents) {
  final neg = cents < 0;
  final abs = cents.abs();
  final dollars = (abs ~/ 100).toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  final c = (abs % 100).toString().padLeft(2, '0');
  return '${neg ? '-' : ''}\$$dollars.$c';
}

/// Parses "45", "45.2", "$1,234.50" into cents; null if not a valid amount.
int? parseCents(String input) {
  final s = input.trim().replaceAll(RegExp(r'[\$,\s]'), '');
  final m = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(s);
  if (m == null) return null;
  final dollars = int.parse(m.group(1)!);
  final frac = (m.group(2) ?? '').padRight(2, '0');
  return dollars * 100 + (frac.isEmpty ? 0 : int.parse(frac));
}
