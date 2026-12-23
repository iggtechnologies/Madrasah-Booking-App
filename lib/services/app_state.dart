import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/booking_models.dart';
import '../utils/date_time_utils.dart';
import 'api_service.dart';

class AppState extends ChangeNotifier {
  static const _tokenKey = 'mh_auth_token';
  static const _urlKey = 'mh_api_url';
  static const activeStatuses = ['pending_admin', 'pending_head', 'approved'];

  final ApiService api = ApiService();

  bool initialized = false;
  bool loading = false;
  String? errorMessage;

  String? myIts;
  String myName = '';
  String myDept = '';
  String myRole = 'coordinator';

  String selectedDate = todayStr();
  int tabIndex = 0; // 0: Schedule, 1: My requests, 2: Approvals, 3: Admin

  List<RoomModel> rooms = [];
  List<TimeSlot> configSlots = [];
  List<String> configDepts = [];
  List<BookingEntry> entries = [];
  List<DayBlock> blocks = [];
  List<ScheduleBatch> schedules = [];
  List<RosterMember> roster = [];

  Timer? _pollTimer;

  bool get isSignedIn => myIts != null && api.token != null;
  bool get isAdmin => myRole == 'admin';
  bool get isHead => myRole == 'head' && myDept.isNotEmpty;
  String get cutoffDate => addDays(todayStr(), -90);

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedUrl = prefs.getString(_urlKey);
      if (savedUrl != null && savedUrl.isNotEmpty) {
        api.baseUrl = savedUrl;
      }
      final savedToken = prefs.getString(_tokenKey);
      if (savedToken != null && savedToken.isNotEmpty) {
        api.token = savedToken;
        try {
          final me = await api.me();
          myIts = me['its']?.toString();
          myName = me['name']?.toString() ?? '';
          myDept = me['dept']?.toString() ?? '';
          myRole = me['role']?.toString() ?? 'coordinator';
          await refreshState();
          _startPolling();
        } catch (_) {
          api.token = null;
          await prefs.remove(_tokenKey);
        }
      }
    } catch (_) {
      // Ensure app still opens even if SharedPreferences fails
    } finally {
      initialized = true;
      notifyListeners();
    }
  }

  Future<void> setServerUrl(String url) async {
    final clean = url.trim().replaceAll(RegExp(r'/+$'), '');
    if (clean.isEmpty) return;
    api.baseUrl = clean;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_urlKey, clean);
    notifyListeners();
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (isSignedIn) refreshState(silent: true);
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _saveAuth(Map<String, dynamic> res) async {
    final token = res['token']?.toString() ?? '';
    final u = Map<String, dynamic>.from(res['user'] as Map);
    api.token = token;
    myIts = u['its']?.toString();
    myName = u['name']?.toString() ?? '';
    myDept = u['dept']?.toString() ?? '';
    myRole = u['role']?.toString() ?? 'coordinator';
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
    await refreshState();
    _startPolling();
  }

  Future<void> login(String its, String password) async {
    final res = await api.login(its, password);
    await _saveAuth(res);
  }

  Future<void> setupPassword(String its, String password) async {
    final res = await api.setupPassword(its, password);
    await _saveAuth(res);
  }

  Future<void> signOut() async {
    try {
      await api.logout();
    } catch (_) {}
    _pollTimer?.cancel();
    api.token = null;
    myIts = null;
    myName = '';
    myDept = '';
    myRole = 'coordinator';
    tabIndex = 0;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    notifyListeners();
  }

  Future<void> refreshState({bool silent = false}) async {
    if (!isSignedIn) return;
    if (!silent) {
      loading = true;
      errorMessage = null;
      notifyListeners();
    }
    try {
      final data = await api.getState();
      rooms = ((data['rooms'] as List?) ?? [])
          .whereType<Map<String, dynamic>>()
          .map(RoomModel.fromJson)
          .toList();
      final cfg = (data['config'] as Map<String, dynamic>?) ?? {};
      configSlots = ((cfg['slots'] as List?) ?? [])
          .whereType<Map<String, dynamic>>()
          .map(TimeSlot.fromJson)
          .toList();
      configDepts = ((cfg['depts'] as List?) ?? []).map((e) => e.toString()).toList();
      entries = ((data['entries'] as List?) ?? [])
          .whereType<Map<String, dynamic>>()
          .map(BookingEntry.fromJson)
          .toList();
      blocks = ((data['blocks'] as List?) ?? [])
          .whereType<Map<String, dynamic>>()
          .map(DayBlock.fromJson)
          .toList();
      schedules = ((data['schedules'] as List?) ?? [])
          .whereType<Map<String, dynamic>>()
          .map(ScheduleBatch.fromJson)
          .toList();
      roster = ((data['roster'] as List?) ?? [])
          .whereType<Map<String, dynamic>>()
          .map(RosterMember.fromJson)
          .toList();

      // Sync current user's latest role/dept from roster
      final me = roster.where((r) => r.id == myIts).toList();
      if (me.isNotEmpty) {
        myName = me.first.name;
        myDept = me.first.dept;
        myRole = me.first.role;
      }
      if (tabIndex == 3 && !isAdmin) tabIndex = 0;
      errorMessage = null;
    } catch (e) {
      if (e is ApiException && e.status == 401) {
        await signOut();
        return;
      }
      errorMessage = "Couldn't reach the booking server. Check your connection.";
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  void setDate(String d) {
    selectedDate = d;
    notifyListeners();
  }

  void setTab(int idx) {
    tabIndex = (idx == 3 && !isAdmin) ? 0 : idx;
    notifyListeners();
  }

  // Derived getters matching web/app.js
  List<RoomModel> get sortedRooms {
    final copy = [...rooms];
    copy.sort((a, b) {
      final c = a.order.compareTo(b.order);
      return c != 0 ? c : a.name.compareTo(b.name);
    });
    return copy;
  }

  List<RoomModel> get activeRooms => sortedRooms.where((r) => r.active).toList();

  List<TimeSlot> get slots {
    final copy = configSlots.where((s) => s.start.isNotEmpty && s.end.isNotEmpty).toList();
    copy.sort((a, b) => mins(a.start).compareTo(mins(b.start)));
    return copy;
  }

  List<String> get depts {
    final set = <String>{...configDepts};
    for (final r in roster) {
      if (r.dept.isNotEmpty) set.add(r.dept);
    }
    return set.toList();
  }

  List<RosterMember> headsOf(String dept) =>
      roster.where((r) => r.role == 'head' && r.dept == dept).toList();

  String roomName(String id) {
    if (id == 'all') return 'All rooms';
    final hit = rooms.where((r) => r.id == id).toList();
    return hit.isNotEmpty ? hit.first.name : 'Removed room';
  }

  String nameOf(String? id) {
    if (id == null || id.isEmpty) return 'Someone';
    if (id == myIts) return 'You';
    final hit = roster.where((r) => r.id == id).toList();
    return hit.isNotEmpty && hit.first.name.isNotEmpty ? hit.first.name : id;
  }

  bool canUseRoom(RoomModel r) =>
      r.onlyDept.isEmpty || isAdmin || myDept == r.onlyDept;

  List<BookingEntry> csvItems([String? date]) {
    final out = <BookingEntry>[];
    for (final s in schedules) {
      for (var i = 0; i < s.rows.length; i++) {
        final r = s.rows[i];
        final rDate = r['date']?.toString() ?? '';
        if (date == null || rDate == date) {
          final kind = r['kind']?.toString() ?? 'reserved';
          out.add(BookingEntry(
            id: 'csv:${s.id}:$i',
            kind: kind,
            status: 'approved',
            room: r['room']?.toString() ?? '',
            date: rDate,
            start: r['start']?.toString() ?? '',
            end: r['end']?.toString() ?? '',
            by: s.by,
            at: s.at,
            title: r['title']?.toString() ?? '',
            dept: r['dept']?.toString() ?? '',
            people: (r['people'] as num?)?.toInt() ?? 0,
            src: 'csv',
            schedId: s.id,
            csvIdx: i,
            schedName: s.name,
          ));
        }
      }
    }
    return out;
  }

  List<BookingEntry> itemsOn(String date) {
    final active = entries.where(
      (e) => e.date == date && (e.kind == 'booking' ? activeStatuses.contains(e.status) : true),
    );
    return [...active, ...csvItems(date)];
  }

  DayBlock? dayBlock(String date, String roomId, [int? s, int? e]) {
    final dow = jsDow(pd(date));
    for (final b in blocks) {
      if (b.room == 'all' || b.room == roomId) {
        if (b.mode == 'weekday' ? b.dow == dow : b.date == date) {
          final hasRange = b.start != null &&
              b.start!.isNotEmpty &&
              b.end != null &&
              b.end!.isNotEmpty;
          if (!hasRange) return b;
          if (s != null && e != null && overlap(s, e, mins(b.start!), mins(b.end!))) {
            return b;
          }
        }
      }
    }
    return null;
  }

  bool isWholeDayBlocked(String date) {
    final ar = activeRooms;
    if (ar.isEmpty) return false;
    return ar.every((r) => dayBlock(date, r.id) != null);
  }

  BookingEntry? findItem(String id) {
    if (id.startsWith('csv:')) {
      final hit = csvItems().where((i) => i.id == id).toList();
      return hit.isNotEmpty ? hit.first : null;
    }
    final hit = entries.where((e) => e.id == id).toList();
    return hit.isNotEmpty ? hit.first : null;
  }

  bool get isMoizGhadiali =>
      myName.trim().toLowerCase() == 'moiz ghadiali' || myIts == '20270202';

  bool get moizExists => roster.any(
        (r) => r.name.trim().toLowerCase() == 'moiz ghadiali' || r.id == '20270202',
      );

  bool canAdminAct(BookingEntry e) =>
      e.kind == 'booking' && e.status == 'pending_admin' && isAdmin;

  bool canHeadAct(BookingEntry e) =>
      e.kind == 'booking' &&
      e.status == 'pending_head' &&
      (moizExists
          ? isMoizGhadiali
          : ((isHead && myDept == e.dept) || (isAdmin && headsOf(e.dept).isEmpty)));

  bool canAct(BookingEntry e) => canAdminAct(e) || canHeadAct(e);

  int get pendingApprovalsCount => entries.where(canAct).length;
}
