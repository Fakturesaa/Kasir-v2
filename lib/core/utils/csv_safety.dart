/// Characters that can start a spreadsheet formula.
const _formulaPrefixes = ['=', '+', '-', '@', '\t', '\r'];

/// Escapes [value] so exported CSV cells cannot be interpreted as formulas by
/// Excel, LibreOffice or Google Sheets (CSV injection).
///
/// Text that starts with a formula character is prefixed with a single quote.
/// Numbers and other values are left untouched. The result is always wrapped
/// in double quotes with embedded quotes doubled.
String csvCell(Object? value) {
  var text = value?.toString() ?? '';
  if (value is! num && _startsWithFormula(text)) {
    text = "'$text";
  }
  return '"${text.replaceAll('"', '""')}"';
}

bool _startsWithFormula(String text) {
  if (text.isEmpty) return false;
  if (_formulaPrefixes.contains(text[0])) return true;
  final trimmed = text.trimLeft();
  return trimmed.isNotEmpty && _formulaPrefixes.contains(trimmed[0]);
}
