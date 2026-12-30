// Runs the app's API layer against local Supabase:
//   node ../../scripts/local.mjs sh -c 'flutter test test/live_api_test.dart \
//     --dart-define=SUPABASE_URL=$SUPABASE_URL --dart-define=SUPABASE_PUBLISHABLE_KEY=$SUPABASE_PUBLISHABLE_KEY'
import 'package:dhiya_ledger/core/api.dart';
import 'package:dhiya_ledger/core/config.dart';
import 'package:dhiya_ledger/core/format.dart';
import 'package:dhiya_ledger/core/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

SupabaseClient client() => SupabaseClient(
  Config.supabaseUrl,
  Config.supabaseKey,
  authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit),
);

void main() {
  final local = Config.supabaseUrl.contains('127.0.0.1');
  test('customers, entries, payments, reminders and statement', () async {
    final api = Api(client());
    final email = 'dart-${const Uuid().v4()}@example.com';
    await api.db.auth.signUp(email: email, password: 'correct-horse-9', data: {'business_name': 'Dart Stores'});
    expect((await api.profile()).businessName, 'Dart Stores');
    await api.updateProfile('Dart & Co', '9000000001');
    expect((await api.profile()).phone, '9000000001');

    final id = await api.createCustomer({'name': 'Ravi 100%', 'mobile': '9876543210', 'description': 'Rice shop'});
    await expectLater(
      api.createCustomer({'name': 'Dup', 'mobile': '9876543210', 'description': ''}),
      throwsA(predicate((Object e) => friendlyError(e).contains('mobile number'))),
    );
    Future<int> count(String search) async =>
        (await api.customers((search: search, month: monthOf(DateTime.now())))).total;
    expect(await count('100%'), 1);
    expect(await count('43210'), 1);
    expect(await count('10_%'), 0, reason: 'wildcards are taken literally');

    final request = const Uuid().v4();
    final debit = {
      'customer_id': id, 'type': 'debit', 'source': 'entry', 'amount': '1500.50',
      'occurred_at': DateTime.now().toUtc().toIso8601String(), 'payment_mode': null, 'reference': null, 'notes': 'Rice',
    };
    final entryId = await api.createEntry(debit, request);
    expect(await api.createEntry(debit, request), entryId, reason: 'a retry must not add a second row');
    final payment = {...debit, 'type': 'credit', 'source': 'payment', 'amount': '500', 'payment_mode': 'upi', 'reference': 'UTR1'};
    await api.createEntry(payment, const Uuid().v4());
    await expectLater(
      api.createEntry(payment, const Uuid().v4()),
      throwsA(predicate((Object e) => friendlyError(e).contains('UTR'))),
    );

    // A second signed-in client, as another device would be.
    final other = Api(client());
    await other.db.auth.signInWithPassword(email: email, password: 'correct-horse-9');
    expect((await other.customer(id))!.balance, 1000.5);

    EntryQuery q({String type = 'all'}) => (customerId: id, type: type, from: null, to: null);
    expect((await api.entries(q())).total, 2);
    expect((await api.entries(q(type: 'credit'))).rows.single.reference, 'UTR1');
    final entry = (await api.entries(q(type: 'debit'))).rows.single;
    await api.updateEntry(entry.id, {'amount': '2000'});
    expect((await api.audit(entityId: entry.id)).map((a) => a.action), ['updated', 'created']);
    final statement = await api.statement(id, DateTime(2020), null);
    expect((statement.closing, statement.received, statement.entries.length), (1500, 500, 2));
    expect((await api.dashboard()).outstanding, 1500);

    await api.updateEntry(entry.id, {'registration_name_1': 'Anbu', 'registration_name_2': 'Meena'});
    expect((await api.entries(q(type: 'debit'))).rows.single.registrationName2, 'Meena');
    await api.createFollowUp({'customer_name': 'Kumar', 'project_name': 'Green Park', 'loan_amount': '4500000', 'bank': 'SBI'});
    final loan = (await api.followUps()).single;
    await api.updateFollowUp(loan.id, {'bank': 'HDFC'});
    expect((await api.followUps()).single.bank, 'HDFC');
    await api.deleteFollowUp(loan.id);
    expect(await api.followUps(), isEmpty);

    await api.createSanction({'sanctioned_on': '2026-12-01', 'applicant': 'Ravi', 'sanction_amount': '5000000', 'disbursement_amount': null});
    final sanction = (await api.sanctions()).single;
    expect((sanction.date, sanction.disbursement), (DateTime.utc(2026, 12), null));
    await api.updateCustomer(id, {'added_on': '2026-10-31'});
    expect(await api.firstCustomerOn(), DateTime.utc(2026, 10, 31));

    await api.createReminder({'customer_id': id, 'description': 'Call', 'amount': null, 'due_at': '2026-01-01T00:00:00Z'});
    var reminder = (await api.reminders(customerId: id)).single;
    expect(reminder.status, ReminderStatus.overdue);
    await api.updateReminder(reminder.id, {'completed_at': DateTime.now().toUtc().toIso8601String()});
    reminder = (await api.reminders()).single;
    expect(reminder.status, ReminderStatus.completed);
    await api.deleteReminder(reminder.id);
    await api.deleteEntry(entry.id);
    expect((await api.customer(id))!.balance, -500);
    await api.deleteCustomer(id);
    expect(await api.customer(id), isNull);
  }, skip: local ? false : 'needs local Supabase');
}
