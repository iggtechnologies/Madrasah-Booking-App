import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madrasah_room_booking/screens/gate_screen.dart';
import 'package:madrasah_room_booking/services/app_state.dart';
import 'package:madrasah_room_booking/theme/app_theme.dart';

void main() {
  testWidgets('GateScreen validates 8-digit ITS and toggles server settings', (tester) async {
    final state = AppState();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(body: SingleChildScrollView(child: GateScreen(state: state))),
      ),
    );

    expect(find.text('Sign in with your ITS'), findsOneWidget);
    await tester.tap(find.text('Sign in'));
    await tester.pump();
    expect(find.text('Enter your 8-digit ITS number.'), findsOneWidget);

    await tester.tap(find.textContaining('Server settings'));
    await tester.pump();
    expect(find.text('Backend API URL'), findsOneWidget);
  });
}
