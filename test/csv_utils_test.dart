import 'package:flutter_test/flutter_test.dart';
import 'package:madrasah_room_booking/models/booking_models.dart';
import 'package:madrasah_room_booking/utils/csv_utils.dart';

void main() {
  group('csv_utils', () {
    test('splitCsv handles quotes, escaped quotes, and BOM', () {
      const input = '\uFEFFdate,room,title\r\n2027-01-04,"Saulat, Room","Meet ""Team"""\r\n';
      final rows = splitCsv(input);
      expect(rows.length, 2);
      expect(rows[0], ['date', 'room', 'title']);
      expect(rows[1], ['2027-01-04', 'Saulat, Room', 'Meet "Team"']);
    });

    test('parseCsvDate supports ISO and DD/MM/YYYY', () {
      expect(parseCsvDate('2027-01-04'), '2027-01-04');
      expect(parseCsvDate('04/01/2027'), '2027-01-04');
      expect(parseCsvDate('31/02/2027'), isNull);
    });

    test('parseCsvTime supports 24h and 12h AM/PM', () {
      expect(parseCsvTime('09:00'), '09:00');
      expect(parseCsvTime('9:00 AM'), '09:00');
      expect(parseCsvTime('2:30 PM'), '14:30');
      expect(parseCsvTime('12:00 AM'), '00:00');
      expect(parseCsvTime('25:00'), isNull);
    });

    test('parseScheduleCsv detects valid rows, self-clashes, and existing clashes', () {
      const rooms = [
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
      final existing = [
        const BookingEntry(
          id: 'e1',
          kind: 'booking',
          status: 'approved',
          room: 'saulat-room',
          date: '2027-01-05',
          start: '10:00',
          end: '11:00',
          by: '12345678',
          at: 1000,
        ),
      ];

      const csv = 'date,start,end,room,type,title,department,people\n'
          '2027-01-04,09:00,10:00,Saulat Room,reserved,Morning prep,General,5\n'
          '2027-01-04,09:30,10:30,Saulat Room,booked,Overlap in file,General,5\n'
          '2027-01-05,10:00,11:00,Saulat Room,reserved,Clashes with DB,General,5\n';

      final res = parseScheduleCsv(csv, rooms, (d) => d == '2027-01-05' ? existing : []);
      expect(res.fatal, isNull);
      expect(res.rows.length, 3);
      expect(res.rows[0].err, isNull);
      expect(res.rows[0].warn, isNull);
      expect(res.rows[1].err, 'Clashes with an earlier row in this file');
      expect(res.rows[2].err, isNull);
      expect(res.rows[2].warn, contains('Clashes with'));
    });

    test('parseRosterCsv validates 8-digit ITS, duplicates, and roles', () {
      const csv = 'its,name,department,role\n'
          '12345678,Ali,General,admin\n'
          '12345678,Dup,General,coordinator\n'
          '123,Bad ITS,General,head\n';
      final res = parseRosterCsv(csv);
      expect(res.fatal, isNull);
      expect(res.rows.length, 3);
      expect(res.rows[0].err, isNull);
      expect(res.rows[0].role, 'admin');
      expect(res.rows[1].err, 'ITS repeated in this file');
      expect(res.rows[2].err, 'ITS must be 8 digits');
    });
  });
}
