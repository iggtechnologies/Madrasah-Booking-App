import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madrasah_room_booking/models/booking_models.dart';
import 'package:madrasah_room_booking/screens/schedule_screen.dart';
import 'package:madrasah_room_booking/services/app_state.dart';
import 'package:madrasah_room_booking/theme/app_theme.dart';

void main() {
  AppState makeState({bool blocked = false}) {
    final s = AppState();
    s.myIts = '12345678';
    s.myRole = 'admin';
    s.api.token = 'tok';
    s.selectedDate = '2026-12-23';
    s.rooms = const [
      RoomModel(
        id: 'saulat-room',
        name: 'Saulat Room',
        capacity: 50,
        order: 1,
        active: true,
        onlyDept: '',
        map: [
          Point2D(x: 0.1, y: 0.1),
          Point2D(x: 0.3, y: 0.1),
          Point2D(x: 0.3, y: 0.3),
        ],
      ),
    ];
    s.configSlots = const [TimeSlot(start: '09:00', end: '10:00')];
    if (blocked) {
      s.blocks = const [
        DayBlock(
          id: 'b1',
          mode: 'date',
          date: '2026-12-23',
          room: 'all',
          reason: 'Annual Holiday',
          by: '12345678',
          at: 1000,
        ),
      ];
    }
    return s;
  }

  testWidgets('ScheduleScreen shows grid and floor plan when day is not blocked', (tester) async {
    final state = makeState(blocked: false);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(body: SingleChildScrollView(child: ScheduleScreen(state: state))),
      ),
    );
    expect(find.text('Saulat Room'), findsOneWidget);
    expect(find.text('Where the rooms are (second floor)'), findsOneWidget);
  });

  testWidgets('ScheduleScreen hides grid and shows block reason when whole day is blocked', (tester) async {
    final state = makeState(blocked: true);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(body: SingleChildScrollView(child: ScheduleScreen(state: state))),
      ),
    );
    expect(find.text('Annual Holiday'), findsOneWidget);
    expect(find.text('Where the rooms are (second floor)'), findsNothing);
  });
}
