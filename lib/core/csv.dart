/// RFC 4180 CSV with CRLF line endings.
String toCsv(List<List<String>> rows) =>
    '${rows.map((r) => r.map(csvCell).join(',')).join('\r\n')}\r\n';

/// Quotes a cell when needed, and defuses spreadsheet formulas: a text cell
/// starting with = + - @ would run as a formula in Excel or Sheets.
String csvCell(String value) {
  var v = value;
  final isNumber = RegExp(r'^-?\d+(\.\d+)?$').hasMatch(v);
  if (!isNumber && v.isNotEmpty && '=+-@\t\r'.contains(v[0])) v = "'$v";
  if (v.contains(RegExp(r'[",\r\n]'))) {
    return '"${v.replaceAll('"', '""')}"';
  }
  return v;
}
