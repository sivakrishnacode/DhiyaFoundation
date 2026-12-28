import 'package:dhiya_ledger/screens/contact_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late String permission;
  PickedContact? picked;

  Future<void> open(WidgetTester tester) async {
    picked = null;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter_contacts'),
      (call) async => switch (call.method) {
        'permissions.request' || 'permissions.check' => permission,
        'crud.getAll' => [
          {'id': '1', 'displayName': 'Ravi', 'phones': [{'number': '+91 98765 43210', 'label': {'label': 'mobile'}}]},
          {'id': '2', 'displayName': 'Meena', 'phones': [{'number': '9876543211', 'label': {'label': 'mobile'}}]},
          {'id': '3', 'displayName': 'No number', 'phones': <Object>[]},
        ],
        _ => null,
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(onPressed: () async => picked = await pickContact(context), child: const Text('open')),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('contacts can be searched and chosen', (tester) async {
    permission = 'granted';
    await open(tester);
    expect(find.text('Meena'), findsOneWidget);
    expect(find.text('No number'), findsNothing);
    await tester.enterText(find.byType(TextField), '98765 43210');
    await tester.pumpAndSettle();
    expect(find.text('Meena'), findsNothing);
    await tester.tap(find.text('Ravi'));
    await tester.pumpAndSettle();
    expect(picked, (name: 'Ravi', mobile: '9876543210'));
  });

  testWidgets('without access the details can still be typed', (tester) async {
    permission = 'permanentlyDenied';
    await open(tester);
    expect(find.text('Contacts access is off'), findsOneWidget);
    await tester.tap(find.text('Enter details manually'));
    await tester.pumpAndSettle();
    expect(picked, (name: '', mobile: ''));
  });
}
