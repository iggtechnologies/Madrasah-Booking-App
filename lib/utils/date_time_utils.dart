import 'package:intl/intl.dart';

String pad2(int n) => n.toString().padLeft(2, '0');

String ds(DateTime d) => '${d.year}-${pad2(d.month)}-${pad2(d.day)}';

DateTime pd(String s) {
  final parts = s.split('-').map(int.parse).toList();
  return DateTime(parts[0], parts[1], parts[2]);
}

String addDays(String s, int n) {
  final d = pd(s);
  return ds(DateTime(d.year, d.month, d.day + n));
}

int mins(String t) {
  final parts = t.split(':');
  final h = int.tryParse(parts[0]) ?? 0;
  final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
  return h * 60 + m;
}

String fmtT(String t) {
  final m = mins(t);
  final hh = (m ~/ 60) % 24;
  final mm = m % 60;
  final h12 = (hh % 12) == 0 ? 12 : (hh % 12);
  return '$h12:${pad2(mm)} ${hh < 12 ? 'AM' : 'PM'}';
}

String fmtDate(String s) {
  try {
    return DateFormat('EEE, d MMM, y').format(pd(s));
  } catch (_) {
    return s;
  }
}

String fmtStamp(int? ts) {
  if (ts == null || ts <= 0) return '';
  final dt = DateTime.fromMillisecondsSinceEpoch(ts);
  return DateFormat('d MMM, h:mm a').format(dt).toLowerCase();
}

String todayStr() => ds(DateTime.now());

bool overlap(int a, int b, int c, int d) => a < d && c < b;

const List<String> dowShort = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
const List<String> dowLong = [
  'Sunday',
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
];

/// JS getDay() equivalent (0 = Sunday .. 6 = Saturday)
int jsDow(DateTime d) => d.weekday % 7;

const Map<String, String> stateLabels = {
  'pending_admin': 'Awaiting admin',
  'pending_head': 'Awaiting dept head',
  'approved': 'Booked',
  'rejected': 'Rejected',
  'cancelled': 'Cancelled',
  'reserved': 'Reserved',
  'blocked': 'Blocked',
};

const Map<String, String> roleLabels = {
  'coordinator': 'Coordinator',
  'head': 'Department head',
  'admin': 'Admin',
};
