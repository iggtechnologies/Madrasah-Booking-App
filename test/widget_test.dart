import 'package:flutter_test/flutter_test.dart';
import 'package:madrasah_room_booking/main.dart';
import 'package:madrasah_room_booking/utils/csv_utils.dart';
import 'package:madrasah_room_booking/utils/date_time_utils.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('date and time formatting & overlap helpers', () {
    expect(fmtT('09:00'), '9:00 AM');
    expect(fmtT('17:30'), '5:30 PM');
    expect(overlap(540, 600, 570, 630), isTrue);
    expect(overlap(540, 600, 600, 660), isFalse);
    expect(parseCsvDate('04/01/2027'), '2027-01-04');
    expect(parseCsvTime('2:30 PM'), '14:30');
  });

  testWidgets('MadrasahBookingApp renders header and sign-in gate', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MadrasahBookingApp());
    await tester.pumpAndSettle();
    expect(find.text('Madrasah Hamidiyah Meeting Room Booking App'), findsOneWidget);
    expect(find.text('Sign in with your ITS'), findsOneWidget);
  });
}
