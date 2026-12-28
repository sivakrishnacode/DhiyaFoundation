import 'dart:typed_data';

import 'package:dhiya_ledger/core/api.dart';
import 'package:dhiya_ledger/core/files.dart';
import 'package:dhiya_ledger/core/providers.dart';
import 'package:dhiya_ledger/screens/attachment_widgets.dart';
import 'package:dhiya_ledger/screens/customer_form.dart';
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
  Future<void> createEntry(Map<String, Object?> values, String requestId) async {
    calls.add('entry');
    savedEntry = values;
  }

  @override
  Future<void> uploadAttachment(String customerId, PickedFile f) async {
    if (failUpload && f.name == 'two.pdf') throw const AppException('Upload failed');
    calls.add(f.name);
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

    final save = find.widgetWithText(FilledButton, 'Add customer');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Upload failed'), findsOneWidget);
    expect(find.text('one.pdf'), findsNothing);
    expect(api.calls, ['customer', 'entry', 'one.pdf']);

    api.failUpload = false;
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(api.calls, ['customer', 'entry', 'one.pdf', 'update', 'two.pdf']);
    expect(api.savedCustomer!['mobile'], '9876543210');
    expect((api.savedEntry!['type'], api.savedEntry!['amount']), ('debit', '1500.50'));
    expect(result, 'c1');
  });
}
