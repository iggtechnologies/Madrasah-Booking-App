import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final int status;
  final String message;
  final String? code;
  ApiException(this.status, this.message, {this.code});

  @override
  String toString() => message;
}

class ApiService {
  String baseUrl;
  String? token;

  ApiService({String? baseUrl, this.token})
      : baseUrl = baseUrl ?? defaultBaseUrl();

  static const String productionUrl =
      'https://meeting-room-booking-app-for-saifee.onrender.com';

  static String defaultBaseUrl() {
    return productionUrl;
  }

  Map<String, String> _headers() => {
        'Content-Type': 'application/json',
        if (token != null && token!.isNotEmpty) 'Authorization': 'Bearer $token',
      };

  Future<dynamic> _req(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    late http.Response res;
    switch (method) {
      case 'GET':
        res = await http.get(uri, headers: _headers()).timeout(const Duration(seconds: 30));
        break;
      case 'POST':
        res = await http
            .post(uri, headers: _headers(), body: jsonEncode(body ?? {}))
            .timeout(const Duration(seconds: 30));
        break;
      case 'PATCH':
        res = await http
            .patch(uri, headers: _headers(), body: jsonEncode(body ?? {}))
            .timeout(const Duration(seconds: 30));
        break;
      case 'DELETE':
        res = await http.delete(uri, headers: _headers()).timeout(const Duration(seconds: 30));
        break;
      default:
        throw ApiException(500, 'Unsupported HTTP method $method');
    }

    dynamic decoded;
    try {
      decoded = res.body.isNotEmpty ? jsonDecode(res.body) : {};
    } catch (_) {
      decoded = {'error': res.body};
    }

    if (res.statusCode >= 400) {
      final msg = decoded is Map && decoded['error'] != null
          ? decoded['error'].toString()
          : 'Request failed (${res.statusCode})';
      final code = decoded is Map ? decoded['code']?.toString() : null;
      throw ApiException(res.statusCode, msg, code: code);
    }
    return decoded;
  }

  // Auth
  Future<Map<String, dynamic>> checkIts(String its) async =>
      Map<String, dynamic>.from(await _req('GET', '/api/auth/check/$its') as Map);

  Future<Map<String, dynamic>> setupPassword(String its, String password) async =>
      Map<String, dynamic>.from(await _req('POST', '/api/auth/setup-password', body: {
        'its': its,
        'password': password,
      }) as Map);

  Future<Map<String, dynamic>> login(String its, String password) async =>
      Map<String, dynamic>.from(await _req('POST', '/api/auth/login', body: {
        'its': its,
        'password': password,
      }) as Map);

  Future<void> logout() async => await _req('POST', '/api/auth/logout');

  Future<Map<String, dynamic>> me() async =>
      Map<String, dynamic>.from(await _req('GET', '/api/auth/me') as Map);

  // State
  Future<Map<String, dynamic>> getState() async =>
      Map<String, dynamic>.from(await _req('GET', '/api/state') as Map);

  // Entries
  Future<Map<String, dynamic>> createEntry({
    required String kind,
    required String room,
    required String date,
    required String start,
    required String end,
    required String reason,
    String dept = '',
    int people = 0,
  }) async =>
      Map<String, dynamic>.from(await _req('POST', '/api/entries', body: {
        'kind': kind,
        'room': room,
        'date': date,
        'start': start,
        'end': end,
        'reason': reason,
        'dept': dept,
        'people': people,
      }) as Map);

  Future<void> decideEntry(String id, bool approve, String note) async =>
      await _req('PATCH', '/api/entries/$id/decide', body: {
        'approve': approve,
        'note': note,
      });

  Future<void> cancelEntry(String id) async =>
      await _req('PATCH', '/api/entries/$id/cancel');

  Future<void> deleteEntry(String id) async =>
      await _req('DELETE', '/api/entries/$id');

  // Admin: Rooms
  Future<void> addRoom(String name, int capacity) async =>
      await _req('POST', '/api/rooms', body: {'name': name, 'capacity': capacity});

  Future<void> updateRoom(
    String id, {
    String? name,
    int? capacity,
    String? onlyDept,
    bool? active,
  }) async =>
      await _req('PATCH', '/api/rooms/$id', body: {
        if (name != null) 'name': name,
        if (capacity != null) 'capacity': capacity,
        if (onlyDept != null) 'onlyDept': onlyDept,
        if (active != null) 'active': active,
      });

  Future<void> deleteRoom(String id) async =>
      await _req('DELETE', '/api/rooms/$id');

  // Admin: Config
  Future<void> updateConfig({
    List<Map<String, String>>? slots,
    List<String>? depts,
  }) async =>
      await _req('PATCH', '/api/config', body: {
        if (slots != null) 'slots': slots,
        if (depts != null) 'depts': depts,
      });

  // Admin: Blocks
  Future<void> addBlock({
    required String mode,
    String? date,
    int? dow,
    required String room,
    String? start,
    String? end,
    required String reason,
  }) async =>
      await _req('POST', '/api/blocks', body: {
        'mode': mode,
        if (date != null) 'date': date,
        if (dow != null) 'dow': dow,
        'room': room,
        if (start != null) 'start': start,
        if (end != null) 'end': end,
        'reason': reason,
      });

  Future<void> deleteBlock(String id) async =>
      await _req('DELETE', '/api/blocks/$id');

  // Admin: Roster
  Future<int> bulkUpsertRoster(List<Map<String, dynamic>> people) async {
    final res = await _req('POST', '/api/roster/bulk', body: {'people': people}) as Map;
    return (res['count'] as num?)?.toInt() ?? 0;
  }

  Future<void> deleteRosterMember(String its) async =>
      await _req('DELETE', '/api/roster/$its');

  Future<void> resetRosterSession(String its) async =>
      await _req('DELETE', '/api/roster/$its/session');

  // Admin: Schedules
  Future<void> importSchedule(String name, List<Map<String, dynamic>> rows) async =>
      await _req('POST', '/api/schedules', body: {'name': name, 'rows': rows});

  Future<void> deleteSchedule(String id) async =>
      await _req('DELETE', '/api/schedules/$id');

  Future<void> deleteScheduleRow(String schedId, int idx) async =>
      await _req('DELETE', '/api/schedules/$schedId/rows/$idx');
}
