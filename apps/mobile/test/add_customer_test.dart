import 'dart:typed_data';

import 'package:dhiya_ledger/core/api.dart';
import 'package:dhiya_ledger/core/files.dart';
import 'package:dhiya_ledger/core/format.dart';
import 'package:dhiya_ledger/core/models.dart';
import 'package:dhiya_ledger/core/providers.dart';
import 'package:dhiya_ledger/screens/attachment_widgets.dart';
import 'package:dhiya_ledger/screens/customer/entry_widgets.dart';
import 'package:dhiya_ledger/screens/customer_form.dart';
import 'package:dhiya_ledger/screens/settings_screen.dart';
import 'package:dhiya_ledger/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeApi implements Api {
  final calls = <String>[];
  bool failUpload = true;
  Map<String, Object?>? savedCustomer, savedEntry;

  @override
  Future<String> createCustomer(Map<String, Object?> values) async {
    calls.add('customer');
    savedCustomer = values;
    return 'c1';
  }

  @override
  Future<void> updateCustomer(String id, Map<String, Object?> values) async => calls.add('update');
  @override
  Future<String> createEntry(Map<String, Object?> values, String requestId) async {
    calls.add('entry');
    savedEntry = values;
    return 'e1';
  }

  @override
  Future<void> updateEntry(String id, Map<String, Object?> values) async => calls.add('update $id');
  @override
  Future<void> changePassword(String current, String password) async {
    calls.add('password');
    if (current != 'old-secret') throw const AppException('Your current password is not correct.');
  }

  @override
  Future<void> uploadAttachment(String customerId, PickedFile f, {String? entryId, AttachmentKind kind = AttachmentKind.file}) async {
    if (failUpload && f.name == 'two.pdf') throw const AppException('Upload failed');
    calls.add('${f.name} $entryId');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('a chosen contact, amount and files are saved, and a retry only finishes the rest', (tester) async {
    tester.view.physicalSize = const Size(360, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeApi();
    String? result;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiProvider.overrideWithValue(api)],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                child: const Text('open'),
                onPressed: () async => result = await showForm<String>(
                  context,
                  title: 'Add customer',
                  child: const CustomerForm(contact: (name: 'Ravi', mobile: '9876543210')),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Ravi'), findsOneWidget);
    expect(find.text('9876543210'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, '₹ '), '1,500.50');
    tester.widget<AddFileButtons>(find.byType(AddFileButtons)).onPicked([
      PickedFile('one.pdf', 'application/pdf', Uint8List(1)),
      PickedFile('two.pdf', 'application/pdf', Uint8List(1)),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('two.pdf'), findsOneWidget);

    expect(find.text('Address'), findsNothing);
    expect(find.text('Email (optional)'), findsNothing);
    await tester.enterText(
      find.descendant(of: find.widgetWithText(LabeledField, 'Description (optional)'), matching: find.byType(TextFormField)),
      'Rice bags',
    );

    final save = find.widgetWithText(FilledButton, 'Add customer');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Upload failed'), findsOneWidget);
    expect(find.text('one.pdf'), findsNothing);
    expect(api.calls, ['customer', 'entry', 'one.pdf e1']);

    api.failUpload = false;
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(api.calls, ['customer', 'entry', 'one.pdf e1', 'update', 'two.pdf e1']);
    expect(api.savedCustomer!['mobile'], '9876543210');
    expect((api.savedEntry!['type'], api.savedEntry!['amount']), ('debit', '1500.50'));
    expect((api.savedCustomer!['description'], api.savedEntry!['notes']), ('Rice bags', 'Rice bags'));
    expect(api.savedCustomer!['added_on'], isoDay(toIst(DateTime.now())));
    expect(result, 'c1');
  });

  testWidgets('an entry has files instead of a payment mode, and a retry edits the saved entry', (tester) async {
    tester.view.physicalSize = const Size(360, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeApi();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiProvider.overrideWithValue(api)],
        child: const MaterialApp(home: Scaffold(body: EntryForm(customerId: 'c1', isCredit: true))),
      ),
    );
    expect(find.textContaining('Payment mode'), findsNothing);
    expect(find.text('Camera'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, '₹ '), '200');
    tester.widget<AddFileButtons>(find.byType(AddFileButtons)).onPicked([PickedFile('two.pdf', 'application/pdf', Uint8List(1))]);
    await tester.pump();
    await tester.tap(find.text('Save entry'));
    await tester.pumpAndSettle();
    expect(find.text('Upload failed'), findsOneWidget);
    api.failUpload = false;
    await tester.tap(find.text('Save entry'));
    await tester.pump();
    expect(api.calls, ['entry', 'update e1', 'two.pdf e1']);
    expect(api.savedEntry!['type'], 'credit');
  });

  testWidgets('password change checks the form, then the current password', (tester) async {
    final api = FakeApi();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiProvider.overrideWithValue(api)],
        child: const MaterialApp(home: Scaffold(body: SingleChildScrollView(child: PasswordForm()))),
      ),
    );
    final fields = find.byType(TextFormField);
    final save = find.widgetWithText(FilledButton, 'Change password');
    Future<void> submit(String current, String next, String confirm) async {
      for (final (i, v) in [current, next, confirm].indexed) {
        await tester.enterText(fields.at(i), v);
      }
      await tester.tap(save);
      await tester.pumpAndSettle();
    }

    await submit('old-secret', 'new-secret', 'other');
    expect(find.text('The passwords do not match'), findsOneWidget);
    expect(api.calls, isEmpty);
    await submit('wrong', 'new-secret', 'new-secret');
    expect(find.text('Your current password is not correct.'), findsOneWidget);
    await submit('old-secret', 'new-secret', 'new-secret');
    expect(find.text('Password changed'), findsOneWidget);
    expect(tester.widget<TextFormField>(fields.first).controller!.text, isEmpty);
  });
}
