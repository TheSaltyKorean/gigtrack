import 'money.dart';

class ParsedReceipt {
  const ParsedReceipt({
    this.amountCents,
    this.date,
    this.vendor,
    this.category,
    this.gallons,
    this.confidence = 0,
  });

  final int? amountCents;
  final DateTime? date;
  final String? vendor;
  final String? category;
  final double? gallons;

  /// 0..1. Below [ReceiptParser.reviewBelow] the UI should ask the user to
  /// double-check the fields.
  final double confidence;
}

/// Lowercase alphanumeric key used to remember a vendor's category.
String vendorKey(String vendor) =>
    vendor.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

typedef _Merchant = (String name, String category);

const _merchants = <_Merchant>[
  // Fuel
  ('Shell', 'gas'), ('Chevron', 'gas'), ('Exxon', 'gas'), ('Mobil', 'gas'),
  ('BP', 'gas'), ('Speedway', 'gas'), ('Circle K', 'gas'), ('Wawa', 'gas'),
  ('Sheetz', 'gas'), ('7-Eleven', 'gas'), ('QuikTrip', 'gas'),
  ('RaceTrac', 'gas'), ('Valero', 'gas'), ('Marathon', 'gas'),
  ('Sunoco', 'gas'), ('Texaco', 'gas'), ('Arco', 'gas'),
  ('Phillips 66', 'gas'), ('Conoco', 'gas'), ('Murphy USA', 'gas'),
  ('Love\'s', 'gas'), ('Pilot', 'gas'), ('Flying J', 'gas'),
  ('Casey\'s', 'gas'), ('Costco', 'gas'), ('Sam\'s Club', 'gas'),
  ('Kwik Trip', 'gas'), ('Maverik', 'gas'), ('Cenex', 'gas'),
  // Car wash
  ('Mister Car Wash', 'car_wash'), ('Autobell', 'car_wash'),
  ('Delta Sonic', 'car_wash'), ('Zips', 'car_wash'), ('Take 5', 'car_wash'),
  // Maintenance
  ('Jiffy Lube', 'maintenance'), ('Valvoline', 'maintenance'),
  ('Discount Tire', 'maintenance'), ('Les Schwab', 'maintenance'),
  ('AutoZone', 'maintenance'), ('O\'Reilly', 'maintenance'),
  ('Advance Auto', 'maintenance'), ('NAPA', 'maintenance'),
  ('Pep Boys', 'maintenance'), ('Firestone', 'maintenance'),
  ('Midas', 'maintenance'), ('Meineke', 'maintenance'),
  ('Safelite', 'maintenance'), ('Mavis', 'maintenance'),
  // Tolls
  ('E-ZPass', 'tolls'), ('SunPass', 'tolls'), ('FasTrak', 'tolls'),
  ('TxTag', 'tolls'), ('PikePass', 'tolls'), ('NTTA', 'tolls'),
  // Parking
  ('ParkMobile', 'parking'), ('SpotHero', 'parking'),
  ('ParkWhiz', 'parking'), ('Impark', 'parking'),
  // Phone
  ('T-Mobile', 'phone'), ('Verizon', 'phone'), ('AT&T', 'phone'),
  ('Mint Mobile', 'phone'), ('Visible', 'phone'),
  // Insurance
  ('Progressive', 'insurance'), ('GEICO', 'insurance'),
  ('State Farm', 'insurance'), ('Allstate', 'insurance'),
  ('Root Insurance', 'insurance'),
];

final _keywordCategories = <(RegExp, String)>[
  (RegExp(r'car\s*wash|carwash|auto\s*spa', caseSensitive: false), 'car_wash'),
  (RegExp(r'\btoll|ez-?pass|sunpass|fastrak', caseSensitive: false), 'tolls'),
  (RegExp(r'parking|garage|\bpark\b', caseSensitive: false), 'parking'),
  (
    RegExp(
      r'oil change|lube|\btires?\b|brake|alignment|mechanic|auto repair',
      caseSensitive: false,
    ),
    'maintenance',
  ),
  (RegExp(r'insurance|premium due', caseSensitive: false), 'insurance'),
  (
    RegExp(
      r'unleaded|\bregular\b|\bdiesel\b|\bfuel\b|gallons?|\bgal\b|pump\s*#?\d',
      caseSensitive: false,
    ),
    'gas',
  ),
];

const _months = {
  'jan': 1,
  'feb': 2,
  'mar': 3,
  'apr': 4,
  'may': 5,
  'jun': 6,
  'jul': 7,
  'aug': 8,
  'sep': 9,
  'oct': 10,
  'nov': 11,
  'dec': 12,
};

/// Reads the plain text of a receipt (from on-device OCR) into fields.
/// Pure Dart, no network: handles the common gas, car wash, parking and
/// in-app receipt layouts, and says how sure it is.
class ReceiptParser {
  ReceiptParser({DateTime Function()? now, Map<String, String>? learned})
    : _now = now ?? DateTime.now,
      _learned = learned ?? const {};

  /// Fields the user previously corrected: [vendorKey] -> category.
  final Map<String, String> _learned;
  final DateTime Function() _now;

  static const reviewBelow = 0.75;

  static final _money = RegExp(
    r'(?<![\d.])\$?\s?(\d{1,3}(?:,\d{3})+|\d+)\.(\d{2})(?!\d)',
  );
  static final _totalWords = RegExp(
    r'\b(grand\s+total|total\s+due|amount\s+due|balance\s+due|total\s+sale|sale\s+total|total|amount|balance|sale)\b',
    caseSensitive: false,
  );
  static final _notTotal = RegExp(
    r'sub\s*-?\s*total|tax|\btip\b|change|cash|tender|saving|discount|points|rewards?',
    caseSensitive: false,
  );

  ParsedReceipt parse(String text) {
    final lines = text
        .split(RegExp(r'[\r\n]+'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final (amount, byKeyword) = _total(lines);
    final date = _date(text);
    final merchant = _knownMerchant(text);
    final vendor = merchant?.$1 ?? _headerVendor(lines);
    final gallons = _gallons(text);
    final category = _category(vendor, merchant?.$2, text, gallons);

    var score = 0.0;
    if (amount != null) score += byKeyword ? 0.5 : 0.2;
    if (date != null) score += 0.2;
    if (vendor != null) score += merchant != null ? 0.2 : 0.1;
    if (category != null) score += 0.1;

    return ParsedReceipt(
      amountCents: amount,
      date: date,
      vendor: vendor,
      category: category,
      gallons: gallons,
      confidence: score.clamp(0, 1),
    );
  }

  List<int> _amounts(String line) => [
    for (final m in _money.allMatches(line))
      int.parse(m.group(1)!.replaceAll(',', '')) * 100 + int.parse(m.group(2)!),
  ];

  /// (cents, foundNextToATotalKeyword)
  (int?, bool) _total(List<String> lines) {
    int? best;
    var bestWeight = 0;
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final m = _totalWords.firstMatch(line);
      if (m == null || _notTotal.hasMatch(line)) continue;
      var amounts = _amounts(line);
      if (amounts.isEmpty && i + 1 < lines.length) {
        amounts = _amounts(lines[i + 1]);
      }
      if (amounts.isEmpty) continue;
      final word = m.group(1)!.toLowerCase();
      final weight = word.contains('due') || word.startsWith('grand')
          ? 3
          : word == 'total'
          ? 2
          : 1;
      final value = amounts.reduce((a, b) => a > b ? a : b);
      if (weight > bestWeight ||
          (weight == bestWeight && value > (best ?? 0))) {
        best = value;
        bestWeight = weight;
      }
    }
    if (best != null) return (best, true);

    final all = [for (final l in lines) ..._amounts(l)];
    if (all.isEmpty) return (null, false);
    return (all.reduce((a, b) => a > b ? a : b), false);
  }

  DateTime? _date(String text) {
    final now = _now();
    final found = <(int, DateTime)>[];

    void add(int index, int y, int m, int d) {
      if (y < 100) y += 2000;
      if (m < 1 || m > 12 || d < 1 || d > 31) return;
      final dt = DateTime(y, m, d);
      if (dt.month != m) return; // e.g. Feb 31 rolled over
      if (dt.isAfter(now.add(const Duration(days: 1)))) return;
      if (dt.isBefore(DateTime(now.year - 5, now.month, now.day))) return;
      found.add((index, dt));
    }

    for (final m in RegExp(
      r'(?<!\d)(\d{4})-(\d{1,2})-(\d{1,2})(?!\d)',
    ).allMatches(text)) {
      add(
        m.start,
        int.parse(m.group(1)!),
        int.parse(m.group(2)!),
        int.parse(m.group(3)!),
      );
    }
    for (final m in RegExp(
      r'(?<!\d)(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{4}|\d{2})(?!\d)',
    ).allMatches(text)) {
      var a = int.parse(m.group(1)!);
      var b = int.parse(m.group(2)!);
      // US order (month first); fall back to day first when that can't be.
      if (a > 12 && b <= 12) {
        final t = a;
        a = b;
        b = t;
      }
      add(m.start, int.parse(m.group(3)!), a, b);
    }
    const mon = r'(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\.?';
    for (final m in RegExp(
      '$mon\\s+(\\d{1,2})(?:st|nd|rd|th)?,?\\s+(\\d{4})',
      caseSensitive: false,
    ).allMatches(text)) {
      add(
        m.start,
        int.parse(m.group(3)!),
        _months[m.group(1)!.toLowerCase()]!,
        int.parse(m.group(2)!),
      );
    }
    for (final m in RegExp(
      '(\\d{1,2})\\s+$mon,?\\s+(\\d{4})',
      caseSensitive: false,
    ).allMatches(text)) {
      add(
        m.start,
        int.parse(m.group(3)!),
        _months[m.group(2)!.toLowerCase()]!,
        int.parse(m.group(1)!),
      );
    }
    if (found.isEmpty) return null;
    found.sort((a, b) => a.$1.compareTo(b.$1));
    return found.first.$2;
  }

  _Merchant? _knownMerchant(String text) {
    _Merchant? best;
    var bestIndex = 1 << 30;
    for (final m in _merchants) {
      final pattern = RegExp(
        '(?<![A-Za-z0-9])${RegExp.escape(m.$1).replaceAll(r'\ ', r'\s*')}(?![A-Za-z0-9])',
        caseSensitive: false,
      );
      final hit = pattern.firstMatch(text);
      if (hit != null && hit.start < bestIndex) {
        best = m;
        bestIndex = hit.start;
      }
    }
    return best;
  }

  static final _skipHeader = RegExp(
    r'welcome|thank|receipt|invoice|store\s*#|customer|copy|^\W*$|www\.|\.com|tel|phone|cashier|^order',
    caseSensitive: false,
  );

  String? _headerVendor(List<String> lines) {
    for (final line in lines.take(8)) {
      final letters = RegExp(r'[A-Za-z]').allMatches(line).length;
      final digits = RegExp(r'\d').allMatches(line).length;
      if (letters < 3 || digits > letters ~/ 2) continue;
      if (_skipHeader.hasMatch(line)) continue;
      return _tidy(line);
    }
    return null;
  }

  String _tidy(String s) {
    final cleaned = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    final upper = cleaned == cleaned.toUpperCase();
    if (!upper) return cleaned;
    return cleaned
        .split(' ')
        .map((w) => w.isEmpty ? w : w[0] + w.substring(1).toLowerCase())
        .join(' ');
  }

  double? _gallons(String text) {
    final after = RegExp(
      r'(\d{1,3}\.\d{2,3})\s*(?:gal(?:lons?)?)\b',
      caseSensitive: false,
    );
    final before = RegExp(
      r'\b(?:gallons?|gal)\s*[:=]?\s*(\d{1,3}\.\d{2,3})',
      caseSensitive: false,
    );
    final m = after.firstMatch(text) ?? before.firstMatch(text);
    return m == null ? null : double.tryParse(m.group(1)!);
  }

  String? _category(
    String? vendor,
    String? merchantCategory,
    String text,
    double? gallons,
  ) {
    if (vendor != null) {
      final learned = _learned[vendorKey(vendor)];
      if (learned != null) return learned;
    }
    if (merchantCategory != null) return merchantCategory;
    for (final (re, cat) in _keywordCategories) {
      if (re.hasMatch(text)) return cat;
    }
    return gallons != null ? 'gas' : null;
  }
}

/// Formats a parsed amount for a text field ("45.20").
String centsToField(int cents) =>
    formatCents(cents).replaceAll(RegExp(r'[\$,]'), '');
