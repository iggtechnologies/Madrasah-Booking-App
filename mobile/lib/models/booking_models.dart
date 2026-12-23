class Point2D {
  final double x;
  final double y;
  const Point2D({required this.x, required this.y});

  factory Point2D.fromJson(Map<String, dynamic> j) => Point2D(
        x: (j['x'] as num).toDouble(),
        y: (j['y'] as num).toDouble(),
      );

  Map<String, dynamic> toJson() => {'x': x, 'y': y};
}

class RoomModel {
  final String id;
  final String name;
  final int capacity;
  final int order;
  final bool active;
  final String onlyDept;
  final List<Point2D> map;

  const RoomModel({
    required this.id,
    required this.name,
    required this.capacity,
    required this.order,
    required this.active,
    required this.onlyDept,
    required this.map,
  });

  factory RoomModel.fromJson(Map<String, dynamic> j) => RoomModel(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        capacity: (j['capacity'] as num?)?.toInt() ?? 0,
        order: (j['order'] as num?)?.toInt() ?? 0,
        active: j['active'] != false,
        onlyDept: j['onlyDept']?.toString() ?? '',
        map: ((j['map'] as List?) ?? [])
            .whereType<Map<String, dynamic>>()
            .map(Point2D.fromJson)
            .toList(),
      );
}

class TimeSlot {
  final String start;
  final String end;
  const TimeSlot({required this.start, required this.end});

  factory TimeSlot.fromJson(Map<String, dynamic> j) => TimeSlot(
        start: j['start']?.toString() ?? '',
        end: j['end']?.toString() ?? '',
      );

  Map<String, dynamic> toJson() => {'start': start, 'end': end};
}

class RosterMember {
  final String id; // 8-digit ITS
  final String name;
  final String dept;
  final String role; // coordinator | head | admin
  final bool hasPassword;
  final int? lastSignInAt;

  const RosterMember({
    required this.id,
    required this.name,
    required this.dept,
    required this.role,
    required this.hasPassword,
    this.lastSignInAt,
  });

  factory RosterMember.fromJson(Map<String, dynamic> j) => RosterMember(
        id: j['id']?.toString() ?? j['its']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        dept: j['dept']?.toString() ?? '',
        role: j['role']?.toString() ?? 'coordinator',
        hasPassword: j['hasPassword'] == true,
        lastSignInAt: (j['lastSignInAt'] as num?)?.toInt(),
      );
}

class BookingEntry {
  final String id;
  final String kind; // booking | reserved | blocked
  final String status; // pending_admin | pending_head | approved | rejected | cancelled
  final String room;
  final String date; // YYYY-MM-DD
  final String start; // HH:MM
  final String end; // HH:MM
  final String by;
  final int at;
  final String reason;
  final String title;
  final int people;
  final String dept;
  final String? adminBy;
  final int? adminAt;
  final String? adminNote;
  final String? headBy;
  final int? headAt;
  final String? headNote;
  final String? rejBy;
  final int? rejAt;
  final String? rejNote;
  final String? rejStage;
  final String? cancelBy;
  final int? cancelAt;

  // For CSV-loaded items
  final String src; // 'entry' | 'csv'
  final String? schedId;
  final int? csvIdx;
  final String? schedName;

  const BookingEntry({
    required this.id,
    required this.kind,
    required this.status,
    required this.room,
    required this.date,
    required this.start,
    required this.end,
    required this.by,
    required this.at,
    this.reason = '',
    this.title = '',
    this.people = 0,
    this.dept = '',
    this.adminBy,
    this.adminAt,
    this.adminNote,
    this.headBy,
    this.headAt,
    this.headNote,
    this.rejBy,
    this.rejAt,
    this.rejNote,
    this.rejStage,
    this.cancelBy,
    this.cancelAt,
    this.src = 'entry',
    this.schedId,
    this.csvIdx,
    this.schedName,
  });

  String get state => kind == 'booking' ? status : kind;

  factory BookingEntry.fromJson(Map<String, dynamic> j) => BookingEntry(
        id: j['id']?.toString() ?? '',
        kind: j['kind']?.toString() ?? 'booking',
        status: j['status']?.toString() ?? 'pending_admin',
        room: j['room']?.toString() ?? '',
        date: j['date']?.toString() ?? '',
        start: j['start']?.toString() ?? '',
        end: j['end']?.toString() ?? '',
        by: j['by']?.toString() ?? '',
        at: (j['at'] as num?)?.toInt() ?? 0,
        reason: j['reason']?.toString() ?? '',
        title: j['title']?.toString() ?? '',
        people: (j['people'] as num?)?.toInt() ?? 0,
        dept: j['dept']?.toString() ?? '',
        adminBy: j['adminBy']?.toString(),
        adminAt: (j['adminAt'] as num?)?.toInt(),
        adminNote: j['adminNote']?.toString(),
        headBy: j['headBy']?.toString(),
        headAt: (j['headAt'] as num?)?.toInt(),
        headNote: j['headNote']?.toString(),
        rejBy: j['rejBy']?.toString(),
        rejAt: (j['rejAt'] as num?)?.toInt(),
        rejNote: j['rejNote']?.toString(),
        rejStage: j['rejStage']?.toString(),
        cancelBy: j['cancelBy']?.toString(),
        cancelAt: (j['cancelAt'] as num?)?.toInt(),
        src: 'entry',
      );
}

class DayBlock {
  final String id;
  final String mode; // date | weekday
  final String? date;
  final int? dow; // 0 = Sunday .. 6 = Saturday
  final String room; // room id or 'all'
  final String? start;
  final String? end;
  final String reason;
  final String by;
  final int at;

  const DayBlock({
    required this.id,
    required this.mode,
    this.date,
    this.dow,
    required this.room,
    this.start,
    this.end,
    required this.reason,
    required this.by,
    required this.at,
  });

  factory DayBlock.fromJson(Map<String, dynamic> j) => DayBlock(
        id: j['id']?.toString() ?? '',
        mode: j['mode']?.toString() ?? 'date',
        date: j['date']?.toString(),
        dow: (j['dow'] as num?)?.toInt(),
        room: j['room']?.toString() ?? 'all',
        start: j['start']?.toString(),
        end: j['end']?.toString(),
        reason: j['reason']?.toString() ?? '',
        by: j['by']?.toString() ?? '',
        at: (j['at'] as num?)?.toInt() ?? 0,
      );
}

class ScheduleBatch {
  final String id;
  final String name;
  final int at;
  final String by;
  final String? from;
  final String? to;
  final List<Map<String, dynamic>> rows;

  const ScheduleBatch({
    required this.id,
    required this.name,
    required this.at,
    required this.by,
    this.from,
    this.to,
    required this.rows,
  });

  factory ScheduleBatch.fromJson(Map<String, dynamic> j) => ScheduleBatch(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        at: (j['at'] as num?)?.toInt() ?? 0,
        by: j['by']?.toString() ?? '',
        from: j['from']?.toString(),
        to: j['to']?.toString(),
        rows: ((j['rows'] as List?) ?? []).whereType<Map<String, dynamic>>().toList(),
      );
}
