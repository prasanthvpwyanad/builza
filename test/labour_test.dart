import 'package:builza/data/models/permanent_labour.dart';
import 'package:builza/features/labours/labours_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('labour name matching ignores case and extra spaces', () {
    expect(labourNameKey('  Ravi   Kumar '), 'ravi kumar');
    expect(digitsOnly('+91 98765 43210'), '919876543210');
  });

  testWidgets('labour screen asks to add a permanent labour', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: LaboursScreen())));
    await tester.pump();
    expect(find.text('Permanent labours'), findsOneWidget);
    expect(find.text('Add labour'), findsOneWidget);
    expect(find.text('Sign in to keep permanent labours.'), findsOneWidget);
  });
}
