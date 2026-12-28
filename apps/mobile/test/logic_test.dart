import 'package:dhiya_ledger/core/format.dart';
import 'package:dhiya_ledger/core/models.dart';
import 'package:dhiya_ledger/core/validators.dart';
import 'package:dhiya_ledger/screens/customer/reports_tab.dart';
import 'package:flutter_test/flutter_test.dart';

// These cases match packages/core/src/core.test.ts, so both apps behave alike.
void main() {
  test('money uses Indian grouping and shows paise only when present', () {
    expect(formatMoney(1234567), '₹12,34,567');
    expect(formatMoney(1234.5), '₹1,234.50');
    expect(formatMoney(0.05), '₹0.05');
    expect(formatMoney(-50), '-₹50');
    expect(formatMoney(0), '₹0');
  });

  test('dates are in IST', () {
    expect(formatDate(DateTime.utc(2026, 3, 31, 19)), '01 Apr 2026');
    expect(startOfDay(DateTime(2026, 4, 1)).toIso8601String(), '2026-03-31T18:30:00.000Z');
    expect(endOfDay(DateTime(2026, 4, 30)).toIso8601String(), '2026-04-30T18:30:00.000Z');
    final at = DateTime.utc(2026, 4, 1, 3, 45);
    expect(fromIst(toIst(at)), at);
  });

  test('WhatsApp numbers', () {
    expect('${whatsappUri('9876543210', 'a & b')}', 'https://wa.me/919876543210?text=a%20%26%20b');
    expect('${whatsappUri('+6591234567', 'x')}', contains('/6591234567?'));
  });

  test('amounts and contacts are validated', () {
    for (final bad in ['0', '-5', '1.234', 'abc', '']) {
      expect(Validate.amount(bad), isNotNull, reason: bad);
    }
    expect(Validate.amount('1,250.50'), isNull);
    expect(Validate.mobile('98765 43210'), isNull);
    expect(Validate.mobile('12'), isNotNull);
    expect(Validate.optionalEmail(''), isNull);
    expect(Validate.optionalEmail('nope'), isNotNull);
  });

  test('month totals have no float drift', () {
    LedgerEntry e(double amount) => LedgerEntry.fromJson({
      'id': '1', 'customer_id': 'c', 'type': 'debit', 'source': 'entry', 'amount': amount,
      'occurred_at': '2026-04-05T00:00:00Z', 'payment_mode': null, 'reference': null, 'notes': '', 'running_balance': 0,
    });
    expect(monthlyTotals([e(0.1), e(0.2)]).single.debit, 0.3);
  });
}
