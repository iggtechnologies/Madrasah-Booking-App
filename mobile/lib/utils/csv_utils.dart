import '../models/booking_models.dart';
import 'date_time_utils.dart';

List<List<String>> splitCsv(String text) {
  final rows = <List<String>>[];
  var row = <String>[];
  var cur = StringBuffer();
  var q = false;
  if (text.startsWith('\uFEFF')) text = text.substring(1);

  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (q) {
      if (c == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          cur.write('"');
          i++;
        } else {
          q = false;
        }
      } else {
        cur.write(c);
      }
    } else if (c == '"') {
      q = true;
    } else if (c == ',' || c == ';' || c == '\t') {
      row.add(cur.toString());
      cur.clear();
    } else if (c == '\n') {
      row.add(cur.toString());
      rows.add(row);
      row = <String>[];
      cur.clear();
    } else if (c != '\r') {
      cur.write(c);
    }
  }
  if (cur.isNotEmpty || row.isNotEmpty) {
    row.add(cur.toString());
    rows.add(row);
  }
  return rows;
}

String? parseCsvDate(String s) {
  s = s.trim();
  final iso = RegExp(r'^(\d{4})[-\/.](\d{1,2})[-\/.](\d{1,2})$').firstMatch(s);
  int y, mo, d;
  if (iso != null) {
    y = int.parse(iso.group(1)!);
    mo = int.parse(iso.group(2)!);
    d = int.parse(iso.group(3)!);
  } else {
    final dmy = RegExp(r'^(\d{1,2})[-\/.](\d{1,2})[-\/.](\d{4})$').firstMatch(s);
    if (dmy == null) return null;
    d = int.parse(dmy.group(1)!);
    mo = int.parse(dmy.group(2)!);
    y = int.parse(dmy.group(3)!);
  }
  final dt = DateTime(y, mo, d);
  if (dt.year != y || dt.month != mo || dt.day != d) return null;
  return ds(dt);
}

String? parseCsvTime(String s) {
  final m = RegExp(r'^(\d{1,2})(?:[:.](\d{2}))?(?::\d{2})?\s*(am|pm)?$', caseSensitive: false)
      .firstMatch(s.trim());
  if (m == null) return null;
  var hh = int.parse(m.group(1)!);
  final mm = int.parse(m.group(2) ?? '0');
  final ap = m.group(3)?.toLowerCase();
  if (ap != null) {
    if (hh < 1 || hh > 12) return null;
    if (ap == 'pm' && hh < 12) hh += 12;
    if (ap == 'am' && hh == 12) hh = 0;
  }
  if (hh > 24 || mm > 59 || (hh == 24 && mm > 0)) return null;
  return '${pad2(hh)}:${pad2(mm)}';
}

class ParsedScheduleRow {
  final int line;
  final String rawDate;
  final String rawRoom;
  String? date;
  String? start;
  String? end;
  String? room;
  String? kind;
  String title;
  String dept;
  int people;
  String? err;
  String? warn;

  ParsedScheduleRow({
    required this.line,
    required this.rawDate,
    required this.rawRoom,
    this.date,
    this.start,
    this.end,
    this.room,
    this.kind,
    this.title = '',
    this.dept = '',
    this.people = 0,
    this.err,
    this.warn,
  });

  Map<String, dynamic> toUploadMap() => {
        'date': date,
        'start': start,
        'end': end,
        'room': room,
        'kind': kind,
        'title': title,
        'dept': dept,
        'people': people,
      };
}

class ScheduleCsvResult {
  final String? fatal;
  final List<ParsedScheduleRow> rows;
  const ScheduleCsvResult({this.fatal, this.rows = const []});
}

ScheduleCsvResult parseScheduleCsv(
  String text,
  List<RoomModel> rooms,
  List<BookingEntry> Function(String date) itemsOn,
) {
  final raw = splitCsv(text).where((r) => r.any((x) => x.trim().isNotEmpty)).toList();
  if (raw.length < 2) {
    return const ScheduleCsvResult(fatal: 'The file needs a header row and at least one schedule row.');
  }

  const aliases = {
    'date': ['date', 'day'],
    'start': ['start', 'start time', 'from', 'start_time'],
    'end': ['end', 'end time', 'to', 'until', 'end_time'],
    'time': ['time', 'slot', 'timing'],
    'room': ['room', 'room name', 'venue'],
    'type': ['type', 'status', 'kind'],
    'title': ['title', 'reason', 'purpose', 'event', 'description'],
    'dept': ['department', 'dept'],
    'people': ['people', 'no of people', 'number of people', 'attendees', 'pax', 'persons'],
  };

  final hd = raw[0].map((x) => x.trim().toLowerCase()).toList();
  final col = <String, int>{};
  for (final k in aliases.keys) {
    col[k] = hd.indexWhere((x) => aliases[k]!.contains(x));
  }
  if ((col['date'] ?? -1) < 0 ||
      (col['room'] ?? -1) < 0 ||
      ((col['time'] ?? -1) < 0 && ((col['start'] ?? -1) < 0 || (col['end'] ?? -1) < 0))) {
    return const ScheduleCsvResult(
      fatal: 'The header row must have date, room, and either start and end or a time column.',
    );
  }

  final taken = <ParsedScheduleRow>[];
  final rows = <ParsedScheduleRow>[];

  for (var i = 1; i < raw.length; i++) {
    final r = raw[i];
    String g(String k) {
      final idx = col[k] ?? -1;
      return idx >= 0 && idx < r.length ? r[idx].trim() : '';
    }

    final title = g('title');
    final dept = g('dept');
    final o = ParsedScheduleRow(
      line: i + 1,
      rawDate: g('date'),
      rawRoom: g('room'),
      title: title.length > 120 ? title.substring(0, 120) : title,
      dept: dept.length > 60 ? dept.substring(0, 60) : dept,
      people: int.tryParse(g('people')) ?? 0,
    );

    o.date = parseCsvDate(g('date'));
    var a = g('start');
    var b = g('end');
    if ((a.isEmpty || b.isEmpty) && g('time').isNotEmpty) {
      final parts = g('time').split(RegExp(r'\s*(?:-|–|to)\s*', caseSensitive: false));
      if (parts.length >= 2) {
        a = parts[0];
        b = parts[1];
      }
    }
    o.start = parseCsvTime(a);
    o.end = parseCsvTime(b);

    final rn = g('room').toLowerCase();
    if (rn == 'all' || rn == 'all rooms') {
      o.room = 'all';
    } else {
      final match = rooms.where((x) => x.name.trim().toLowerCase() == rn).toList();
      o.room = match.isNotEmpty ? match.first.id : null;
    }

    final t = g('type').toLowerCase();
    if (t.isEmpty || t.startsWith('res')) {
      o.kind = 'reserved';
    } else if (t.startsWith('bl')) {
      o.kind = 'blocked';
    } else if (t.startsWith('book') || t.startsWith('approved') || t.startsWith('confirm')) {
      o.kind = 'booking';
    }

    if (o.date == null) {
      o.err = 'Date not understood';
    } else if (o.start == null || o.end == null) {
      o.err = 'Time not understood';
    } else if (mins(o.end!) <= mins(o.start!)) {
      o.err = 'End is not after start';
    } else if (o.room == null) {
      o.err = 'No room with this name';
    } else if (o.kind == null) {
      o.err = 'Type must be reserved, blocked or booked';
    } else {
      final s = mins(o.start!);
      final e = mins(o.end!);
      final selfClash = taken.any(
        (x) =>
            x.date == o.date &&
            (x.room == o.room || x.room == 'all' || o.room == 'all') &&
            overlap(s, e, mins(x.start!), mins(x.end!)),
      );
      if (selfClash) {
        o.err = 'Clashes with an earlier row in this file';
      } else {
        final hits = itemsOn(o.date!).where(
          (x) =>
              (x.room == o.room || x.room == 'all' || o.room == 'all') &&
              overlap(s, e, mins(x.start), mins(x.end)),
        );
        if (hits.isNotEmpty) {
          final hit = hits.first;
          o.warn = 'Clashes with ${(stateLabels[hit.state] ?? hit.state).toLowerCase()} ${fmtT(hit.start)}';
        }
        taken.add(o);
      }
    }
    rows.add(o);
  }
  return ScheduleCsvResult(rows: rows);
}

class ParsedRosterRow {
  final int line;
  final String its;
  final String name;
  final String dept;
  final String? role;
  String? err;

  ParsedRosterRow({
    required this.line,
    required this.its,
    required this.name,
    required this.dept,
    required this.role,
    this.err,
  });
}

class RosterCsvResult {
  final String? fatal;
  final List<ParsedRosterRow> rows;
  const RosterCsvResult({this.fatal, this.rows = const []});
}

String? normRole(String t) {
  t = t.trim().toLowerCase();
  if (t.isEmpty || t.startsWith('co') || t.startsWith('member') || t.startsWith('user')) {
    return 'coordinator';
  }
  if (t.startsWith('head') || t.startsWith('hod') || t.startsWith('dep')) return 'head';
  if (t.startsWith('adm')) return 'admin';
  return null;
}

RosterCsvResult parseRosterCsv(String text) {
  final raw = splitCsv(text).where((r) => r.any((x) => x.trim().isNotEmpty)).toList();
  if (raw.length < 2) {
    return const RosterCsvResult(fatal: 'The file needs a header row and at least one person.');
  }
  const aliases = {
    'its': ['its', 'its no', 'its number', 'its id', 'ejamaat', 'user name', 'username'],
    'name': ['name', 'full name', 'coordinator', 'co-ordinator', 'coordinator name'],
    'dept': ['department', 'dept'],
    'role': ['role', 'access', 'type'],
  };
  final hd = raw[0].map((x) => x.trim().toLowerCase()).toList();
  final col = <String, int>{};
  for (final k in aliases.keys) {
    col[k] = hd.indexWhere((x) => aliases[k]!.contains(x));
  }
  if ((col['its'] ?? -1) < 0 || (col['name'] ?? -1) < 0) {
    return const RosterCsvResult(fatal: 'The header row must have its and name columns.');
  }
  final seen = <String>{};
  final rows = <ParsedRosterRow>[];
  for (var i = 1; i < raw.length; i++) {
    final r = raw[i];
    String g(String k) {
      final idx = col[k] ?? -1;
      return idx >= 0 && idx < r.length ? r[idx].trim() : '';
    }

    final its = g('its').replaceAll(RegExp(r'\s'), '');
    final nameRaw = g('name');
    final deptRaw = g('dept');
    final row = ParsedRosterRow(
      line: i + 1,
      its: its,
      name: nameRaw.length > 80 ? nameRaw.substring(0, 80) : nameRaw,
      dept: deptRaw.length > 60 ? deptRaw.substring(0, 60) : deptRaw,
      role: normRole(g('role')),
    );
    if (!RegExp(r'^\d{8}$').hasMatch(row.its)) {
      row.err = 'ITS must be 8 digits';
    } else if (row.name.isEmpty) {
      row.err = 'Name is missing';
    } else if (row.role == null) {
      row.err = 'Role must be coordinator, head or admin';
    } else if (seen.contains(row.its)) {
      row.err = 'ITS repeated in this file';
    } else {
      seen.add(row.its);
    }
    rows.add(row);
  }
  return RosterCsvResult(rows: rows);
}

String buildScheduleTemplateCsv(List<RoomModel> activeRooms, List<String> depts) {
  final rm = activeRooms.map((r) => r.name).toList();
  final a = rm.isNotEmpty ? rm[0] : 'Room A';
  final b = rm.length > 1 ? rm[1] : a;
  final c = rm.length > 2 ? rm[2] : a;
  var d = todayStr();
  do {
    d = addDays(d, 1);
  } while (jsDow(pd(d)) != 1);
  final dep = depts.isNotEmpty ? depts[0] : '';
  return [
    'date,start,end,room,type,title,department,people',
    '$d,09:00,11:00,"$a",reserved,Weekly staff meeting,$dep,12',
    '${addDays(d, 1)},14:00,16:00,"$b",blocked,Maintenance,,',
    '${addDays(d, 2)},10:00,12:00,"$c",booked,Training session,$dep,20',
    '${addDays(d, 3)},09:00,21:00,all,blocked,Closed for event,,',
  ].join('\r\n') + '\r\n';
}

String buildRosterTemplateCsv(List<RosterMember> roster) {
  final list = roster.isNotEmpty
      ? roster
      : [
          const RosterMember(
            id: '00000000',
            name: 'Sample Admin',
            dept: '',
            role: 'admin',
            hasPassword: false,
          )
        ];
  String q(String v) => '"${v.replaceAll('"', '""')}"';
  final lines = ['its,name,department,role'];
  for (final r in list) {
    lines.add('${r.id},${q(r.name)},${q(r.dept)},${r.role}');
  }
  return '${lines.join('\r\n')}\r\n';
}

String buildBookingsExportCsv(
  List<BookingEntry> entries,
  List<BookingEntry> csvItems,
  String Function(String roomId) roomName,
  String Function(String its) memberName,
) {
  String q(Object? v) => '"${(v ?? '').toString().replaceAll('"', '""')}"';
  final rows = <List<Object?>>[
    ['date', 'start', 'end', 'room', 'type', 'status', 'title', 'department', 'people', 'requested_by'],
  ];
  final sorted = [...entries]..sort((a, b) {
      final dc = a.date.compareTo(b.date);
      return dc != 0 ? dc : mins(a.start).compareTo(mins(b.start));
    });
  for (final e in sorted) {
    rows.add([
      e.date,
      e.start,
      e.end,
      roomName(e.room),
      e.kind,
      e.status,
      e.reason.isNotEmpty ? e.reason : e.title,
      e.dept,
      e.people,
      memberName(e.by),
    ]);
  }
  for (final i in csvItems) {
    rows.add([
      i.date,
      i.start,
      i.end,
      roomName(i.room),
      i.kind,
      'schedule',
      i.title,
      i.dept,
      i.people,
      '',
    ]);
  }
  return rows.map((r) => r.map(q).join(',')).join('\r\n');
}
