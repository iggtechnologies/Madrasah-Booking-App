import 'package:flutter_test/flutter_test.dart';
import 'package:madrasah_room_booking/utils/date_time_utils.dart';

void main() {
  group('date_time_utils', () {
    test('pad2 pads single digits', () {
      expect(pad2(0), '00');
      expect(pad2(7), '07');
      expect(pad2(12), '12');
    });

    test('ds and pd round-trip YYYY-MM-DD dates', () {
      final d = DateTime(2026, 12, 22);
      expect(ds(d), '2026-12-22');
      expect(pd('2026-12-22'), d);
    });

    test('addDays shifts dates across month and year boundaries', () {
      expect(addDays('2026-12-31', 1), '2027-01-01');
      expect(addDays('2027-01-01', -1), '2026-12-31');
      expect(addDays('2026-12-22', 7), '2026-12-29');
    });

    test('mins converts HH:MM to minutes', () {
      expect(mins('00:00'), 0);
      expect(mins('09:30'), 570);
      expect(mins('21:00'), 1260);
    });

    test('fmtT formats 24h time to 12h AM/PM', () {
      expect(fmtT('00:00'), '12:00 AM');
      expect(fmtT('09:05'), '9:05 AM');
      expect(fmtT('12:00'), '12:00 PM');
      expect(fmtT('17:30'), '5:30 PM');
    });

    test('overlap detects intersecting intervals only', () {
      expect(overlap(540, 600, 570, 630), isTrue);
      expect(overlap(540, 600, 540, 600), isTrue);
      expect(overlap(540, 600, 600, 660), isFalse);
      expect(overlap(600, 660, 540, 600), isFalse);
    });

    test('jsDow maps Sunday=0 through Saturday=6', () {
      expect(jsDow(DateTime(2026, 12, 20)), 0); // Sunday
      expect(jsDow(DateTime(2026, 12, 21)), 1); // Monday
      expect(jsDow(DateTime(2026, 12, 26)), 6); // Saturday
    });
  });
}
