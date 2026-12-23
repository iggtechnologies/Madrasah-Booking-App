import 'package:flutter_test/flutter_test.dart';
import 'package:madrasah_room_booking/models/booking_models.dart';

void main() {
  group('booking_models', () {
    test('RoomModel parses polygon coordinates and defaults', () {
      final room = RoomModel.fromJson({
        'id': 'library',
        'name': 'Library',
        'capacity': 10,
        'order': 5,
        'active': true,
        'onlyDept': 'Umoor Taalimiyah',
        'map': [
          {'x': 0.4, 'y': 0.45},
          {'x': 0.55, 'y': 0.45},
          {'x': 0.55, 'y': 0.6},
        ],
      });
      expect(room.id, 'library');
      expect(room.capacity, 10);
      expect(room.onlyDept, 'Umoor Taalimiyah');
      expect(room.map.length, 3);
      expect(room.map.first.toJson(), {'x': 0.4, 'y': 0.45});
    });

    test('BookingEntry state reflects status for booking and kind otherwise', () {
      final booking = BookingEntry.fromJson({
        'id': 'b1',
        'kind': 'booking',
        'status': 'pending_head',
        'room': 'saulat-room',
        'date': '2026-12-23',
        'start': '10:00',
        'end': '11:00',
        'by': '12345678',
        'at': 1000,
      });
      expect(booking.state, 'pending_head');

      final reserved = BookingEntry.fromJson({
        'id': 'r1',
        'kind': 'reserved',
        'status': 'approved',
        'room': 'saulat-room',
        'date': '2026-12-23',
        'start': '11:00',
        'end': '12:00',
        'by': '12345678',
        'at': 1000,
      });
      expect(reserved.state, 'reserved');
    });

    test('DayBlock and ScheduleBatch parse JSON cleanly', () {
      final blk = DayBlock.fromJson({
        'id': 'blk1',
        'mode': 'weekday',
        'dow': 5,
        'room': 'all',
        'reason': 'Friday',
        'by': '12345678',
        'at': 2000,
      });
      expect(blk.mode, 'weekday');
      expect(blk.dow, 5);

      final batch = ScheduleBatch.fromJson({
        'id': 's1',
        'name': 'Jan 2027',
        'at': 3000,
        'by': '12345678',
        'from': '2027-01-01',
        'to': '2027-01-31',
        'rows': [
          {'date': '2027-01-04', 'room': 'saulat-room'}
        ],
      });
      expect(batch.name, 'Jan 2027');
      expect(batch.rows.length, 1);
    });
  });
}
