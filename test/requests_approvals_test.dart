import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madrasah_room_booking/models/booking_models.dart';
import 'package:madrasah_room_booking/screens/approvals_screen.dart';
import 'package:madrasah_room_booking/screens/requests_screen.dart';
import 'package:madrasah_room_booking/services/app_state.dart';
import 'package:madrasah_room_booking/theme/app_theme.dart';

void main() {
  testWidgets('RequestsScreen renders empty state and own requests', (tester) async {
    final state = AppState()
      ..myIts = '12345678'
      ..myRole = 'coordinator'
      ..rooms = const [
        RoomModel(
          id: 'saulat-room',
          name: 'Saulat Room',
          capacity: 50,
          order: 1,
          active: true,
          onlyDept: '',
          map: [],
        ),
      ];

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(body: SingleChildScrollView(child: RequestsScreen(state: state))),
      ),
    );
    expect(find.textContaining('You have no requests yet'), findsOneWidget);

    state.entries = const [
      BookingEntry(
        id: 'e1',
        kind: 'booking',
        status: 'pending_admin',
        room: 'saulat-room',
        date: '2026-12-23',
        start: '10:00',
        end: '11:00',
        by: '12345678',
        at: 1000,
        reason: 'Board review',
        dept: 'General',
        people: 12,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(body: SingleChildScrollView(child: RequestsScreen(state: state))),
      ),
    );
    expect(find.text('Saulat Room · General'), findsOneWidget);
    expect(find.text('View'), findsOneWidget);
  });

  testWidgets('ApprovalsScreen shows pending request for admin', (tester) async {
    final state = AppState()
      ..myIts = '12345678'
      ..myRole = 'admin'
      ..rooms = const [
        RoomModel(
          id: 'saulat-room',
          name: 'Saulat Room',
          capacity: 50,
          order: 1,
          active: true,
          onlyDept: '',
          map: [],
        ),
      ]
      ..entries = const [
        BookingEntry(
          id: 'e1',
          kind: 'booking',
          status: 'pending_admin',
          room: 'saulat-room',
          date: '2026-12-23',
          start: '10:00',
          end: '11:00',
          by: '87654321',
          at: 1000,
          reason: 'Parent meeting',
          dept: 'General',
          people: 8,
        ),
      ];

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(body: SingleChildScrollView(child: ApprovalsScreen(state: state))),
      ),
    );
    expect(find.text('Approve as admin'), findsOneWidget);
    expect(find.text('Review'), findsOneWidget);
  });
}
