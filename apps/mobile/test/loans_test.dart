import 'package:dhiya_ledger/core/api.dart';
import 'package:dhiya_ledger/core/models.dart';
import 'package:dhiya_ledger/core/providers.dart';
import 'package:dhiya_ledger/core/theme.dart';
import 'package:dhiya_ledger/screens/customer/details_tab.dart';
import 'package:dhiya_ledger/screens/customer/entry_widgets.dart';
import 'package:dhiya_ledger/screens/customers_screen.dart';
import 'package:dhiya_ledger/screens/dashboard_screen.dart';
import 'package:dhiya_ledger/screens/follow_ups_screen.dart';
import 'package:dhiya_ledger/screens/reminders_screen.dart';
import 'package:dhiya_ledger/screens/sanctions_screen.dart';
import 'package:dhiya_ledger/screens/settings_screen.dart';
import 'package:dhiya_ledger/screens/share_table.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

Customer customer(String name, String addedOn) => Customer.fromJson({
  'id': name, 'code': 'CUS', 'name': name, 'mobile': '9876543210', 'description': '', 'is_active': true, 'added_on': addedOn,
  'total_credit': 0, 'total_debit': 0, 'total_received': 0, 'balance': 0, 'registration_name_1': 'Anbu', 'registration_name_2': '',
});

Attachment photo(String name) =>
    Attachment.fromJson({'id': name, 'customer_id': 'c1', 'name': name, 'mime_type': 'image/png', 'created_at': '2026-11-12T00:00:00Z'});

class FakeApi implements Api {
  final loans = <Map<String, Object?>>[];
  final updates = <Map<String, Object?>>[];
  final queries = <CustomerQuery>[];
  final files = <AttachmentKind, List<Attachment>>{};

  @override
  Future<PageOf<Customer>> customers(CustomerQuery q, {int page = 0}) async {
    queries.add(q);
    return PageOf([customer('Meena', '2026-12-01'), customer('Ravi', '2026-11-30'), customer('Selvi', '2026-11-02')], 3);
  }

  @override
  Future<DateTime?> firstCustomerOn() async => DateTime.utc(2026, 11, 2);
  @override
  Future<List<FollowUpLoan>> followUps() async =>
      [for (final l in loans) FollowUpLoan.fromJson({...l, 'id': 'f1', 'loan_amount': num.parse('${l['loan_amount']}'), 'created_at': '2026-12-01T00:00:00Z'})];
  @override
  Future<void> createFollowUp(Map<String, Object?> values) async => loans.add(values);
  final sanctionRows = <Map<String, Object?>>[];
  @override
  Future<List<Sanction>> sanctions() async => [
    for (final s in sanctionRows)
      Sanction.fromJson({...s, 'id': 's1', 'sanction_amount': num.parse('${s['sanction_amount']}'), 'disbursement_amount': num.tryParse('${s['disbursement_amount']}')}),
  ];
  @override
  Future<void> createSanction(Map<String, Object?> values) async => sanctionRows.add(values);
  @override
  Future<void> updateCustomer(String id, Map<String, Object?> values) async => updates.add(values);
  @override
  Future<List<Attachment>> attachments(String customerId, {String? entryId, AttachmentKind kind = AttachmentKind.file}) async => files[kind] ?? [];
  @override
  Future<List<AuditEntry>> audit({String? customerId, String? entityId}) async => [];
  @override
  Future<List<Reminder>> reminders({String? customerId}) async => [];
  @override
  Future<Profile> profile() async => Profile.fromJson({'business_name': 'Sri Stores', 'phone': null});
  @override
  Future<Dashboard> dashboard() async => Dashboard.fromJson({
    'total_customers': 0, 'active_customers': 0, 'total_credit': 0, 'total_debit': 0, 'total_outstanding': 0, 'total_advance': 0,
    'payments_received': 0, 'pending_customers': 0, 'upcoming_reminders': 0, 'overdue_reminders': 0,
  });
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> show(WidgetTester tester, Api api, Widget home) async {
  tester.view.physicalSize = const Size(360, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: [apiProvider.overrideWithValue(api)], child: MaterialApp(theme: buildTheme(), home: home)));
  await tester.pumpAndSettle();
}

LedgerEntry entry(String type) => LedgerEntry.fromJson({
  'id': 'e1', 'customer_id': 'c1', 'type': type, 'source': 'entry', 'amount': 100, 'occurred_at': '2026-11-12T00:00:00Z',
  'payment_mode': 'cash', 'reference': 'OLD1', 'notes': '', 'running_balance': 100,
});

void main() {
  testWidgets('customers are grouped by the month they were added, with a month filter', (tester) async {
    final api = FakeApi();
    await show(tester, api, const CustomersScreen());
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('Word bill'), findsNWidgets(2));
    expect(find.byType(ChoiceChip), findsNothing);
    await tester.tap(find.text('All months'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('November 2026').last);
    await tester.pumpAndSettle();
    expect(api.queries.last, (search: '', month: '2026-11'));
  });

  testWidgets('personal details have the registration below the description', (tester) async {
    final api = FakeApi()..files[AttachmentKind.registration] = [photo('reg.png')];
    await show(tester, api, Scaffold(body: DetailsTab(customer('Ravi', '2026-12-01'))));
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Description') < top('Registration') && top('Registration') < top('Register value') && top('Register value') < top('Customer ID'), isTrue);
    expect(find.text('reg.png'), findsOneWidget);
    // The registration photo exists, so only register value and the general files can be added.
    expect(find.text('Camera'), findsNWidgets(2));
    expect(find.text('PDF'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(1), 'Meena');
    await tester.tap(find.text('Save names'));
    await tester.pumpAndSettle();
    expect(find.text('Names saved'), findsOneWidget);
    expect(api.updates.single, {'registration_name_1': 'Anbu', 'registration_name_2': 'Meena'});
  });

  testWidgets('a debit entry has no registration, payment mode or reference', (tester) async {
    await show(tester, FakeApi(), Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => openEntry(c, entry('debit')), child: const Text('open')))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Photos and PDFs'), findsOneWidget);
    for (final gone in ['Registration', 'Register value', 'Payment mode', 'Reference / UTR']) {
      expect(find.text(gone), findsNothing);
    }
  });

  testWidgets('a credit entry has no registration', (tester) async {
    await show(tester, FakeApi(), Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => openEntry(c, entry('credit')), child: const Text('open')))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Registration'), findsNothing);
    expect(find.text('Payment mode'), findsOneWidget);
  });

  testWidgets('a sanction is added, listed and can be shared', (tester) async {
    final api = FakeApi();
    await show(tester, api, const SanctionsScreen());
    expect(find.byType(ShareTableButton), findsNothing);
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    for (final (i, v) in ['HLC', 'Ravi', 'Meena', 'Meena', 'A-1', '50,00,000', '40,00,000'].indexed) {
      await tester.enterText(fields.at(i), v);
    }
    await tester.tap(find.widgetWithText(FilledButton, 'Add sanction'));
    await tester.pumpAndSettle();
    expect((api.sanctionRows.single['applicant'], api.sanctionRows.single['disbursement_amount']), ('Ravi', '4000000'));
    expect(find.text('Co-applicant: Meena'), findsOneWidget);
    expect(find.byType(ShareTableButton), findsOneWidget);
  });

  testWidgets('reminders open from settings and go back to it', (tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const SettingsScreen()),
        GoRoute(path: '/reminders', builder: (_, _) => const RemindersScreen()),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(overrides: [apiProvider.overrideWithValue(FakeApi())], child: MaterialApp.router(theme: buildTheme(), routerConfig: router)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reminders'));
    await tester.pumpAndSettle();
    expect(find.text('No reminders here'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Change password'), findsWidgets);
  });

  testWidgets('a long list becomes several pictures', (tester) async {
    final images = await tester.runAsync(
      () => TableImage(title: 'T', columns: ['No.', 'Name', 'Amount'], amounts: 1, rows: [for (var i = 0; i < 41; i++) ['$i', 'A long name ' * 6, '₹1']], total: ['', 'Total', '₹41']).render(),
    );
    expect(images, hasLength(2));
  });

  testWidgets('a follow-up loan is added and shown on the dashboard', (tester) async {
    final api = FakeApi();
    await show(tester, api, const FollowUpsScreen());
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    for (final (i, v) in ['Kumar', 'Green Park', '45,00,000', 'SBI'].indexed) {
      await tester.enterText(fields.at(i), v);
    }
    await tester.tap(find.widgetWithText(FilledButton, 'Add loan'));
    await tester.pumpAndSettle();
    expect(api.loans.single, {'customer_name': 'Kumar', 'project_name': 'Green Park', 'loan_amount': '4500000', 'bank': 'SBI'});
    expect(find.text('₹45,00,000'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await show(tester, api, const DashboardScreen());
    expect(find.text('₹45,00,000 in total'), findsOneWidget);
    expect(find.text('Kumar'), findsNothing);
    for (final gone in ['Payments received', 'Pending payments', 'Upcoming reminders', 'Who owes you most']) {
      expect(find.text(gone), findsNothing);
    }
  });
}
