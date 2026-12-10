import 'package:intl/intl.dart';

/// Number formatting for nutrition values.
///
/// All functions take the locale name (for example `de` or `en`) so that
/// German users see `1.240` and `4,5 g` while English users see `1,240` and
/// `4.5 g`. Get it in a widget with `AppLocalizations.of(context).localeName`.
///
/// Rounding follows the EU guidance for nutrition labels:
/// - kcal: whole numbers
/// - grams: one decimal, whole grams from 10 g upwards
/// - salt below 1 g: two decimals
///
/// Values are stored with full precision; only the display is rounded.

/// Rounds half away from zero to [decimals] places, without the binary
/// floating-point trap (2.675 must become 2.68, not 2.67).
double roundHalfUp(double value, int decimals) {
  final factor = _pow10(decimals);
  // toStringAsFixed(6) removes tiny binary errors such as 267.49999999999997
  // before rounding.
  final shifted = double.parse((value * factor).toStringAsFixed(6));
  return shifted.round() / factor;
}

double _pow10(int n) {
  var result = 1.0;
  for (var i = 0; i < n; i++) {
    result *= 10;
  }
  return result;
}

String _number(double value, int maxDecimals, String locale) {
  final format = NumberFormat.decimalPattern(locale)
    ..minimumFractionDigits = 0
    ..maximumFractionDigits = maxDecimals;
  return format.format(roundHalfUp(value, maxDecimals));
}

/// `1240.4` → `1.240` (de) / `1,240` (en).
String formatKcal(double kcal, String locale) => _number(kcal, 0, locale);

/// A body weight without unit, at most one decimal: `78.4` → `78,4`,
/// `80` → `80`.
String formatKg(double kg, String locale) => _number(kg, 1, locale);

/// Litres from ml, at most two decimals: `1250` → `1,25`, `2000` → `2`,
/// `330` → `0,33`.
String formatLitres(int ml, String locale) => _number(ml / 1000, 2, locale);

/// A body mass index, always one decimal: `17.43` → `17,4`, `20` → `20,0`.
String formatBmi(double bmi, String locale) =>
    (NumberFormat.decimalPattern(locale)
          ..minimumFractionDigits = 1
          ..maximumFractionDigits = 1)
        .format(roundHalfUp(bmi, 1));

/// Grams of a nutrient: `4.46` → `4,5`, `12.4` → `12`, `0.04` → `0`.
String formatGrams(double grams, String locale) =>
    _number(grams, grams.abs() >= 10 ? 0 : 1, locale);

/// Salt: `0.1075` → `0,11`, `1.56` → `1,6`.
String formatSalt(double grams, String locale) =>
    _number(grams, grams.abs() < 1 ? 2 : 1, locale);

/// An amount the user ate or drank: `60` → `60 g`, `200` → `200 ml`,
/// `12.5` → `12,5 g`.
String formatAmount(
  double amount, {
  required bool isLiquid,
  required String locale,
}) {
  final unit = isLiquid ? 'ml' : 'g';
  return '${_number(amount, 1, locale)} $unit';
}

/// A range of amounts with one unit: `300–400 g`, `1.000–1.500 ml`.
String formatAmountRange(
  double min,
  double max, {
  required bool isLiquid,
  required String locale,
}) {
  final unit = isLiquid ? 'ml' : 'g';
  return '${_number(min, 1, locale)}–${_number(max, 1, locale)} $unit';
}

/// Parses a number the user typed in the language [locale] (`de`, `en`).
/// Returns null for empty or invalid text.
///
/// - Decimal comma or point: `4,5` and `4.5` are both 4.5 (people type
///   either, whatever the keyboard shows).
/// - A thousands separator counts only in the language's own style and with
///   full groups of three digits: `2.000` and `1.234,5` in German, `2,000`
///   and `1,234.5` in English. So `1.000 ml` is 1000 ml in German – never
///   1 ml – and `1,000` is 1 (German decimal comma).
double? parseUserNumber(String text, String locale) {
  final cleaned = text.replaceAll(_spaces, '');
  if (cleaned.isEmpty) return null;
  final (:group, :decimal) = _separators(locale);
  final String plain;
  if (_groupedNumber(group, decimal).hasMatch(cleaned)) {
    plain = cleaned.replaceAll(group, '').replaceAll(decimal, '.');
  } else {
    plain = cleaned.replaceAll(',', '.');
  }
  final value = double.tryParse(plain);
  if (value == null || value.isNaN || value.isInfinite) return null;
  return value;
}

/// Parses a whole number the user typed in the language [locale], for
/// example a calorie goal: `2000`, or with the language's thousands
/// separator `2.000` (German) / `2,000` (English). Everything else (a
/// decimal, a separator in the wrong place) is null – so `2.000` can never
/// become 2.
int? parseUserInt(String text, String locale) {
  final cleaned = text.replaceAll(_spaces, '');
  if (RegExp(r'^\d+$').hasMatch(cleaned)) return int.tryParse(cleaned);
  final (:group, :decimal) = _separators(locale);
  // Thousands separators, but no decimal part.
  if (_groupedNumber(group, decimal).hasMatch(cleaned) &&
      !cleaned.contains(decimal)) {
    return int.tryParse(cleaned.replaceAll(group, ''));
  }
  return null;
}

/// Spaces (also the non-breaking one) the user may type inside a number.
final _spaces = RegExp(r'\s');

/// The thousands and decimal separators of [locale]: `.` and `,` in German,
/// `,` and `.` in English.
({String group, String decimal}) _separators(String locale) {
  final symbols = NumberFormat.decimalPattern(locale).symbols;
  return (group: symbols.GROUP_SEP, decimal: symbols.DECIMAL_SEP);
}

/// A number with thousands separators in full groups, for example
/// `12.345,6` (German). The first group does not start with 0, so `0.500`
/// stays a decimal number (0.5).
RegExp _groupedNumber(String group, String decimal) => RegExp(
  '^[1-9]\\d{0,2}(${RegExp.escape(group)}\\d{3})+'
  '(${RegExp.escape(decimal)}\\d+)?\$',
);

/// A number to put into a text field: no thousands separator (the user would
/// read `1.000` back as 1.0), up to [maxDecimals] decimals (default one).
/// `1000` → `1000`, `12.5` → `12,5` (de) / `12.5` (en).
///
/// Forms that edit stored values use more decimals, so editing a food does
/// not silently turn 0,03 g salt into 0 g.
String formatInputNumber(double value, String locale, {int maxDecimals = 1}) {
  final format = NumberFormat.decimalPattern(locale)
    ..turnOffGrouping()
    ..minimumFractionDigits = 0
    ..maximumFractionDigits = maxDecimals;
  return format.format(roundHalfUp(value, maxDecimals));
}
