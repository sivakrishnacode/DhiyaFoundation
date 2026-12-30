import 'package:intl/intl.dart';

// Dates are shown and filtered in Indian time on every device, as on the web.
const _ist = Duration(hours: 5, minutes: 30);
final _whole = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
final _paise = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);

String formatMoney(num value) {
  final paise = (value.abs() * 100).round();
  final text = paise % 100 == 0 ? _whole.format(paise ~/ 100) : _paise.format(paise / 100);
  return value < 0 && paise > 0 ? '-$text' : text;
}

/// Wall-clock fields in IST. Use only for display and pickers.
DateTime toIst(DateTime at) => at.toUtc().add(_ist);

/// The instant for wall-clock fields chosen in IST.
DateTime fromIst(DateTime wall) =>
    DateTime.utc(wall.year, wall.month, wall.day, wall.hour, wall.minute).subtract(_ist);

String formatDate(DateTime at) => DateFormat('dd MMM yyyy').format(toIst(at));
String formatDateTime(DateTime at) => DateFormat('dd MMM yyyy, h:mm a').format(toIst(at));
String isoDay(DateTime wall) => DateFormat('yyyy-MM-dd').format(wall);

/// A date without a time, kept as midnight UTC so that it is the same day in IST.
DateTime parseDay(String day) => DateTime.parse('${day}T00:00:00Z');
DateTime today() {
  final now = toIst(DateTime.now());
  return DateTime.utc(now.year, now.month, now.day);
}

DateTime startOfDay(DateTime wall) => fromIst(DateTime.utc(wall.year, wall.month, wall.day));

/// Exclusive bound that includes the whole of [wall].
DateTime endOfDay(DateTime wall) => fromIst(DateTime.utc(wall.year, wall.month, wall.day + 1));

/// A month is written yyyy-MM and always means Indian time, as in packages/core/src/loans.ts.
String monthOf(DateTime at) => DateFormat('yyyy-MM').format(toIst(at));
DateTime _firstDay(String month) => DateTime.parse('$month-01T00:00:00Z');
String monthName(String month) => DateFormat('MMMM yyyy').format(_firstDay(month));

/// Its first day and that of the next month, for date columns.
({String from, String to}) monthDays(String month) {
  final first = _firstDay(month);
  return (from: isoDay(first), to: isoDay(DateTime.utc(first.year, first.month + 1)));
}

/// Newest first, from the month of [first] to that of [now].
List<String> monthsSince(DateTime first, DateTime now) {
  final last = monthOf(first);
  var month = _firstDay(monthOf(now));
  final months = <String>[];
  while (DateFormat('yyyy-MM').format(month).compareTo(last) >= 0) {
    months.add(DateFormat('yyyy-MM').format(month));
    month = DateTime.utc(month.year, month.month - 1);
  }
  return months;
}

/// Adds in paise, so a long list does not collect floating point error.
double sumAmounts(Iterable<double> amounts) => amounts.fold(0, (sum, n) => sum + (n * 100).round()) / 100;

String balanceLabel(num balance) => balance > 0
    ? 'You will get'
    : balance < 0
    ? 'Advance'
    : 'Settled';

/// wa.me needs a country code; ten digits without a + are taken as Indian.
Uri whatsappUri(String mobile, String text) {
  final digits = mobile.replaceAll(RegExp(r'\D'), '');
  final full = digits.length == 10 && !mobile.trim().startsWith('+') ? '91$digits' : digits;
  return Uri.parse('https://wa.me/$full?text=${Uri.encodeComponent(text)}');
}
