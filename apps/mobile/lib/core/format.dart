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

DateTime startOfDay(DateTime wall) => fromIst(DateTime.utc(wall.year, wall.month, wall.day));

/// Exclusive bound that includes the whole of [wall].
DateTime endOfDay(DateTime wall) => fromIst(DateTime.utc(wall.year, wall.month, wall.day + 1));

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
