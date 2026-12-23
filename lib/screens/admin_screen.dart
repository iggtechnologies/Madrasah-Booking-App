import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../models/booking_models.dart';
import '../services/api_service.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/csv_utils.dart';
import '../utils/date_time_utils.dart';

class AdminScreen extends StatefulWidget {
  final AppState state;
  const AdminScreen({super.key, required this.state});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final _newRoomName = TextEditingController();
  final _newRoomCap = TextEditingController();
  TimeOfDay? _slotStart;
  TimeOfDay? _slotEnd;

  String _blockMode = 'date';
  String _blockDate = '';
  int _blockDow = 1;
  String _blockRoom = 'all';
  TimeOfDay? _blockStart;
  TimeOfDay? _blockEnd;
  final _blockReason = TextEditingController();

  final _newDept = TextEditingController();

  final _roIts = TextEditingController();
  final _roName = TextEditingController();
  final _roDept = TextEditingController();
  String _roRole = 'coordinator';
  RosterCsvResult? _rosterCsv;

  final _csvName = TextEditingController();
  bool _csvSkip = true;
  ScheduleCsvResult? _schedCsv;

  @override
  void dispose() {
    _newRoomName.dispose();
    _newRoomCap.dispose();
    _blockReason.dispose();
    _newDept.dispose();
    _roIts.dispose();
    _roName.dispose();
    _roDept.dispose();
    _csvName.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _save(Future<void> Function() fn, [String? ok]) async {
    try {
      await fn();
      await widget.state.refreshState(silent: true);
      if (ok != null) _toast(ok);
    } on ApiException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast("Couldn't reach the booking server.");
    }
  }

  String _todToStr(TimeOfDay t) => '${pad2(t.hour)}:${pad2(t.minute)}';

  @override
  Widget build(BuildContext context) {
    if (!widget.state.isAdmin) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _roomsCard(),
        const SizedBox(height: 14),
        _slotsCard(),
        const SizedBox(height: 14),
        _blocksCard(),
        const SizedBox(height: 14),
        _deptsCard(),
        const SizedBox(height: 14),
        _rosterCard(),
        const SizedBox(height: 14),
        _scheduleCsvCard(),
      ],
    );
  }

  Widget _roomsCard() {
    final rooms = widget.state.sortedRooms;
    final depts = widget.state.depts;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Rooms', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text(
              'Rename a room, set its capacity, or limit it to one department. Hidden rooms keep their history but cannot be booked.',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 10),
            if (rooms.isEmpty)
              const Text('No rooms yet.', style: TextStyle(color: AppColors.muted, fontSize: 13)),
            ...rooms.map((r) => _RoomRow(
                  key: ValueKey('${r.id}_${r.name}_${r.capacity}_${r.onlyDept}_${r.active}'),
                  room: r,
                  depts: depts,
                  onRename: (v) => _save(() => widget.state.api.updateRoom(r.id, name: v), 'Room renamed'),
                  onCap: (v) => _save(() => widget.state.api.updateRoom(r.id, capacity: v), 'Capacity saved'),
                  onDept: (v) => _save(() => widget.state.api.updateRoom(r.id, onlyDept: v), 'Saved'),
                  onToggleActive: () => _save(() => widget.state.api.updateRoom(r.id, active: !r.active)),
                  onRemove: () => _save(() => widget.state.api.deleteRoom(r.id), 'Room removed'),
                )),
            const Divider(height: 20),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _newRoomName,
                    decoration: const InputDecoration(labelText: 'New room name'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _newRoomCap,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Capacity'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: () async {
                final n = _newRoomName.text.trim();
                if (n.isEmpty) return _toast('Enter a room name.');
                final cap = int.tryParse(_newRoomCap.text.trim()) ?? 0;
                await _save(() => widget.state.api.addRoom(n, cap), 'Room added');
                _newRoomName.clear();
                _newRoomCap.clear();
              },
              child: const Text('Add room'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _slotsCard() {
    final ss = widget.state.slots;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Time slots', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text(
              'These are the rows of the schedule. A request can cover several slots in a row.',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 10),
            if (ss.isEmpty)
              const Text('No slots yet.', style: TextStyle(color: AppColors.muted, fontSize: 13))
            else
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: ss.map((s) {
                  return Chip(
                    backgroundColor: AppColors.paper,
                    side: const BorderSide(color: AppColors.line),
                    label: Text(
                      '${fmtT(s.start)} – ${fmtT(s.end)}',
                      style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                    ),
                    deleteIcon: const Icon(Icons.close, size: 16),
                    onDeleted: () {
                      final next = ss.where((x) => x != s).map((x) => {'start': x.start, 'end': x.end}).toList();
                      _save(() => widget.state.api.updateConfig(slots: next), 'Saved');
                    },
                  );
                }).toList(),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      final p = await showTimePicker(
                        context: context,
                        initialTime: _slotStart ?? const TimeOfDay(hour: 9, minute: 0),
                      );
                      if (p != null) setState(() => _slotStart = p);
                    },
                    child: Text(_slotStart == null ? 'Starts: --:--' : 'Starts: ${_todToStr(_slotStart!)}'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      final p = await showTimePicker(
                        context: context,
                        initialTime: _slotEnd ?? const TimeOfDay(hour: 10, minute: 0),
                      );
                      if (p != null) setState(() => _slotEnd = p);
                    },
                    child: Text(_slotEnd == null ? 'Ends: --:--' : 'Ends: ${_todToStr(_slotEnd!)}'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: () async {
                if (_slotStart == null || _slotEnd == null) {
                  return _toast('Enter a start time and a later end time.');
                }
                final a = _todToStr(_slotStart!);
                final b = _todToStr(_slotEnd!);
                if (mins(b) <= mins(a)) return _toast('End time must be after start time.');
                if (ss.any((s) => overlap(mins(a), mins(b), mins(s.start), mins(s.end)))) {
                  return _toast('That overlaps an existing slot.');
                }
                final next = [...ss.map((x) => {'start': x.start, 'end': x.end}), {'start': a, 'end': b}];
                await _save(() => widget.state.api.updateConfig(slots: next), 'Saved');
                setState(() {
                  _slotStart = null;
                  _slotEnd = null;
                });
              },
              child: const Text('Add slot'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _blocksCard() {
    final blocks = [...widget.state.blocks]
      ..sort((a, b) => (a.date ?? '').compareTo(b.date ?? ''));
    final rooms = widget.state.sortedRooms;
    final roomOptions = ['all', ...rooms.map((r) => r.id)];
    if (!roomOptions.contains(_blockRoom)) _blockRoom = 'all';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Blocked days', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text(
              'Block a whole day once, or the same weekday every week, for one room or all rooms.',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 10),
            if (blocks.isEmpty)
              const Text('No blocked days.', style: TextStyle(color: AppColors.muted, fontSize: 13))
            else
              ...blocks.map((b) {
                final timeLabel = (b.start != null && b.end != null)
                    ? ' · ${fmtT(b.start!)} – ${fmtT(b.end!)}'
                    : '';
                return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${b.mode == 'weekday' ? 'Every ${dowLong[b.dow ?? 0]}' : fmtDate(b.date ?? '')} · ${widget.state.roomName(b.room)}$timeLabel${b.reason.isNotEmpty ? ' · ${b.reason}' : ''}',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                        _ConfirmButton(
                          label: 'Unblock',
                          onConfirmed: () => _save(() => widget.state.api.deleteBlock(b.id), 'Day unblocked'),
                        ),
                      ],
                    ),
                  );
              }),
            const Divider(height: 20),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _blockMode,
                    decoration: const InputDecoration(labelText: 'Repeat'),
                    items: const [
                      DropdownMenuItem(value: 'date', child: Text('One date')),
                      DropdownMenuItem(value: 'weekday', child: Text('Every week')),
                    ],
                    onChanged: (v) => setState(() => _blockMode = v ?? 'date'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _blockMode == 'date'
                      ? OutlinedButton(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: DateTime.now(),
                              firstDate: DateTime(2024),
                              lastDate: DateTime(2030),
                            );
                            if (picked != null) setState(() => _blockDate = ds(picked));
                          },
                          child: Text(_blockDate.isEmpty ? 'Pick date' : _blockDate),
                        )
                      : DropdownButtonFormField<int>(
                          initialValue: _blockDow,
                          decoration: const InputDecoration(labelText: 'Weekday'),
                          items: const [
                            DropdownMenuItem(value: 1, child: Text('Monday')),
                            DropdownMenuItem(value: 2, child: Text('Tuesday')),
                            DropdownMenuItem(value: 3, child: Text('Wednesday')),
                            DropdownMenuItem(value: 4, child: Text('Thursday')),
                            DropdownMenuItem(value: 5, child: Text('Friday')),
                            DropdownMenuItem(value: 6, child: Text('Saturday')),
                            DropdownMenuItem(value: 0, child: Text('Sunday')),
                          ],
                          onChanged: (v) => setState(() => _blockDow = v ?? 1),
                        ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _blockRoom,
              decoration: const InputDecoration(labelText: 'Room'),
              items: [
                const DropdownMenuItem(value: 'all', child: Text('All rooms')),
                ...rooms.map((r) => DropdownMenuItem(value: r.id, child: Text(r.name))),
              ],
              onChanged: (v) => setState(() => _blockRoom = v ?? 'all'),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      final p = await showTimePicker(
                        context: context,
                        initialTime: _blockStart ?? const TimeOfDay(hour: 9, minute: 0),
                      );
                      if (p != null) setState(() => _blockStart = p);
                    },
                    child: Text(
                      _blockStart == null ? 'Start time (All day)' : 'From: ${_todToStr(_blockStart!)}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      final p = await showTimePicker(
                        context: context,
                        initialTime: _blockEnd ?? const TimeOfDay(hour: 10, minute: 0),
                      );
                      if (p != null) setState(() => _blockEnd = p);
                    },
                    child: Text(
                      _blockEnd == null ? 'End time (All day)' : 'To: ${_todToStr(_blockEnd!)}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                if (_blockStart != null || _blockEnd != null) ...[
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: 'Clear time (All day)',
                    onPressed: () => setState(() {
                      _blockStart = null;
                      _blockEnd = null;
                    }),
                    icon: const Icon(Icons.close, size: 18),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _blockReason,
              decoration: const InputDecoration(labelText: 'Reason'),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: () async {
                if (_blockMode == 'date' && _blockDate.isEmpty) {
                  return _toast('Choose the date to block.');
                }
                if ((_blockStart != null && _blockEnd == null) ||
                    (_blockStart == null && _blockEnd != null)) {
                  return _toast('Select both start and end time, or clear both for all day.');
                }
                String? startStr;
                String? endStr;
                if (_blockStart != null && _blockEnd != null) {
                  startStr = _todToStr(_blockStart!);
                  endStr = _todToStr(_blockEnd!);
                  if (mins(endStr) <= mins(startStr)) {
                    return _toast('End time must be after start time.');
                  }
                }
                await _save(
                  () => widget.state.api.addBlock(
                    mode: _blockMode,
                    date: _blockMode == 'date' ? _blockDate : null,
                    dow: _blockMode == 'weekday' ? _blockDow : null,
                    room: _blockRoom,
                    start: startStr,
                    end: endStr,
                    reason: _blockReason.text.trim(),
                  ),
                  'Day blocked',
                );
                _blockReason.clear();
                setState(() {
                  _blockDate = '';
                  _blockStart = null;
                  _blockEnd = null;
                });
              },
              child: const Text('Block'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _deptsCard() {
    final dp = widget.state.depts;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Departments', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text(
              'Departments come from the access list. The person with the role "head" gives the second approval. If a department has no head, an admin gives both approvals.',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 10),
            if (dp.isEmpty)
              const Text('No departments yet.', style: TextStyle(color: AppColors.muted, fontSize: 13))
            else
              ...dp.map((d) {
                final heads = widget.state.headsOf(d);
                final n = widget.state.roster.where((r) => r.dept == d).length;
                final canRemove = widget.state.configDepts.contains(d) && n == 0;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(d, style: const TextStyle(fontWeight: FontWeight.w600)),
                            Text(
                              '${heads.isNotEmpty ? 'Head: ${heads.map((r) => r.name).join(', ')}' : 'No head yet. Admins give the second approval.'} · $n ${n == 1 ? 'person' : 'people'}',
                              style: const TextStyle(color: AppColors.muted, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      if (canRemove)
                        _ConfirmButton(
                          label: 'Remove',
                          onConfirmed: () {
                            final next = widget.state.configDepts.where((x) => x != d).toList();
                            _save(() => widget.state.api.updateConfig(depts: next), 'Saved');
                          },
                        ),
                    ],
                  ),
                );
              }),
            const Divider(height: 20),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _newDept,
                    decoration: const InputDecoration(labelText: 'New department'),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () async {
                    final n = _newDept.text.trim();
                    if (n.isEmpty) return _toast('Enter a department name.');
                    if (dp.any((x) => x.toLowerCase() == n.toLowerCase())) {
                      return _toast('That department already exists.');
                    }
                    final next = [...widget.state.configDepts, n];
                    await _save(() => widget.state.api.updateConfig(depts: next), 'Saved');
                    _newDept.clear();
                  },
                  child: const Text('Add department'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _rosterCard() {
    final list = [...widget.state.roster]
      ..sort((a, b) {
        final dc = a.dept.compareTo(b.dept);
        return dc != 0 ? dc : a.name.compareTo(b.name);
      });

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Access list', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text(
              'Only people on this list can sign in, with their ITS number as the user name. Upload a CSV with columns: its, name, department, role.',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    final res = await FilePicker.platform.pickFiles(
                      type: FileType.custom,
                      allowedExtensions: ['csv', 'txt'],
                      withData: true,
                    );
                    if (res == null || res.files.isEmpty || res.files.first.bytes == null) return;
                    final text = utf8.decode(res.files.first.bytes!, allowMalformed: true);
                    setState(() => _rosterCsv = parseRosterCsv(text));
                  },
                  icon: const Icon(Icons.upload_file, size: 16),
                  label: const Text('Upload access list CSV'),
                ),
                OutlinedButton(
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: buildRosterTemplateCsv(widget.state.roster)),
                    );
                    _toast('Access list template copied.');
                  },
                  child: const Text('Copy template'),
                ),
              ],
            ),
            if (_rosterCsv != null) ...[
              const SizedBox(height: 8),
              if (_rosterCsv!.fatal != null)
                Text(_rosterCsv!.fatal!, style: const TextStyle(color: AppColors.badFg))
              else ...[
                Text(
                  '${_rosterCsv!.rows.where((r) => r.err == null).length} people ready to add.',
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    OutlinedButton(
                      onPressed: () => setState(() => _rosterCsv = null),
                      child: const Text('Clear'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () async {
                        final good = _rosterCsv!.rows
                            .where((r) => r.err == null)
                            .map((r) => {'its': r.its, 'name': r.name, 'dept': r.dept, 'role': r.role})
                            .toList();
                        if (good.isEmpty) return;
                        await _save(() => widget.state.api.bulkUpsertRoster(good), '${good.length} people added');
                        setState(() => _rosterCsv = null);
                      },
                      child: const Text('Import people'),
                    ),
                  ],
                ),
              ],
            ],
            const Divider(height: 20),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _roIts,
                    keyboardType: TextInputType.number,
                    maxLength: 8,
                    decoration: const InputDecoration(labelText: 'ITS number', counterText: ''),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _roName,
                    decoration: const InputDecoration(labelText: 'Name'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _roDept,
                    decoration: const InputDecoration(labelText: 'Department'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _roRole,
                    decoration: const InputDecoration(labelText: 'Role'),
                    items: const [
                      DropdownMenuItem(value: 'coordinator', child: Text('Coordinator')),
                      DropdownMenuItem(value: 'head', child: Text('Department head')),
                      DropdownMenuItem(value: 'admin', child: Text('Admin')),
                    ],
                    onChanged: (v) => setState(() => _roRole = v ?? 'coordinator'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: () async {
                final its = _roIts.text.trim();
                final name = _roName.text.trim();
                if (!RegExp(r'^\d{8}$').hasMatch(its)) return _toast('ITS must be 8 digits.');
                if (name.isEmpty) return _toast('Enter the name.');
                await _save(
                  () => widget.state.api.bulkUpsertRoster([
                    {'its': its, 'name': name, 'dept': _roDept.text.trim(), 'role': _roRole},
                  ]),
                  'Added to the access list',
                );
                _roIts.clear();
                _roName.clear();
                _roDept.clear();
              },
              child: const Text('Add person'),
            ),
            const Divider(height: 20),
            ...list.map((r) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 220,
                        child: Text(
                          '${r.id} · ${r.name}${r.dept.isNotEmpty ? ' · ${r.dept}' : ''} (${roleLabels[r.role] ?? r.role})',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                      Text(
                        r.lastSignInAt != null
                            ? 'Signed in ${fmtStamp(r.lastSignInAt)}'
                            : (r.hasPassword ? 'Password set' : 'Not yet'),
                        style: const TextStyle(color: AppColors.muted, fontSize: 11),
                      ),
                      if (r.hasPassword || r.lastSignInAt != null)
                        _ConfirmButton(
                          label: 'Reset sign-in',
                          isDanger: false,
                          onConfirmed: () => _save(
                            () => widget.state.api.resetRosterSession(r.id),
                            'Sign-in reset',
                          ),
                        ),
                      if (r.id != widget.state.myIts)
                        _ConfirmButton(
                          label: 'Remove',
                          onConfirmed: () => _save(
                            () => widget.state.api.deleteRosterMember(r.id),
                            'Removed from the access list',
                          ),
                        ),
                    ],
                  ),
                )),
          ],
        ),
      ),
    );
  }

  Widget _scheduleCsvCard() {
    final scheds = [...widget.state.schedules]..sort((a, b) => b.at.compareTo(a.at));
    final good = _schedCsv?.rows
            .where((r) => r.err == null && !(_csvSkip && r.warn != null))
            .toList() ??
        [];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Load a weekly or monthly schedule (CSV)',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            const Text(
              'Columns: date, start, end, room, type, title, department, people. Type is reserved, blocked or booked. Use room all to cover every room.',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    final res = await FilePicker.platform.pickFiles(
                      type: FileType.custom,
                      allowedExtensions: ['csv', 'txt'],
                      withData: true,
                    );
                    if (res == null || res.files.isEmpty || res.files.first.bytes == null) return;
                    final f = res.files.first;
                    if (_csvName.text.isEmpty) {
                      _csvName.text = f.name.replaceAll(RegExp(r'\.csv$', caseSensitive: false), '');
                    }
                    final text = utf8.decode(f.bytes!, allowMalformed: true);
                    setState(() {
                      _schedCsv = parseScheduleCsv(
                        text,
                        widget.state.sortedRooms,
                        widget.state.itemsOn,
                      );
                    });
                  },
                  icon: const Icon(Icons.upload_file, size: 16),
                  label: const Text('Pick CSV file'),
                ),
                OutlinedButton(
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(
                        text: buildScheduleTemplateCsv(
                          widget.state.activeRooms,
                          widget.state.depts,
                        ),
                      ),
                    );
                    _toast('Schedule template copied.');
                  },
                  child: const Text('Copy template'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final csv = buildBookingsExportCsv(
                      widget.state.entries,
                      widget.state.csvItems(),
                      widget.state.roomName,
                      widget.state.nameOf,
                    );
                    await SharePlus.instance.share(ShareParams(text: csv, subject: 'room-bookings-${todayStr()}.csv'));
                  },
                  icon: const Icon(Icons.download, size: 16),
                  label: const Text('Export all bookings (CSV)'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _csvName,
              decoration: const InputDecoration(
                labelText: 'Schedule name',
                hintText: 'January 2027',
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _csvSkip,
              title: const Text('Skip rows that clash with existing bookings', style: TextStyle(fontSize: 13)),
              onChanged: (v) => setState(() => _csvSkip = v ?? true),
            ),
            if (_schedCsv != null) ...[
              if (_schedCsv!.fatal != null)
                Text(_schedCsv!.fatal!, style: const TextStyle(color: AppColors.badFg))
              else ...[
                Text(
                  '${good.length} rows ready to load.',
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    OutlinedButton(
                      onPressed: () => setState(() => _schedCsv = null),
                      child: const Text('Clear'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: good.isEmpty
                          ? null
                          : () async {
                              final name = _csvName.text.trim().isEmpty
                                  ? 'Schedule ${todayStr()}'
                                  : _csvName.text.trim();
                              await _save(
                                () => widget.state.api.importSchedule(
                                  name,
                                  good.map((r) => r.toUploadMap()).toList(),
                                ),
                                '${good.length} rows loaded',
                              );
                              _csvName.clear();
                              setState(() => _schedCsv = null);
                            },
                      child: Text('Load ${good.length} rows onto the schedule'),
                    ),
                  ],
                ),
              ],
            ],
            if (scheds.isNotEmpty) ...[
              const Divider(height: 20),
              const Text('Loaded schedules', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              ...scheds.map((s) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${s.name} · ${s.rows.length} rows${s.from != null ? ' · ${fmtDate(s.from!)} to ${fmtDate(s.to!)}' : ''}',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                        _ConfirmButton(
                          label: 'Remove',
                          onConfirmed: () => _save(
                            () => widget.state.api.deleteSchedule(s.id),
                            'Schedule removed',
                          ),
                        ),
                      ],
                    ),
                  )),
            ],
          ],
        ),
      ),
    );
  }
}

class _RoomRow extends StatefulWidget {
  final RoomModel room;
  final List<String> depts;
  final ValueChanged<String> onRename;
  final ValueChanged<int> onCap;
  final ValueChanged<String> onDept;
  final VoidCallback onToggleActive;
  final VoidCallback onRemove;

  const _RoomRow({
    super.key,
    required this.room,
    required this.depts,
    required this.onRename,
    required this.onCap,
    required this.onDept,
    required this.onToggleActive,
    required this.onRemove,
  });

  @override
  State<_RoomRow> createState() => _RoomRowState();
}

class _RoomRowState extends State<_RoomRow> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _capCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.room.name);
    _capCtrl = TextEditingController(
      text: widget.room.capacity > 0 ? '${widget.room.capacity}' : '',
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _capCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final deptOpts = <String>{...widget.depts, if (widget.room.onlyDept.isNotEmpty) widget.room.onlyDept}.toList();
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(labelText: 'Room name'),
                  onSubmitted: (v) {
                    final t = v.trim();
                    if (t.isNotEmpty && t != widget.room.name) widget.onRename(t);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 1,
                child: TextField(
                  controller: _capCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Seats'),
                  onSubmitted: (v) {
                    final cap = int.tryParse(v.trim()) ?? 0;
                    if (cap != widget.room.capacity) widget.onCap(cap);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: widget.room.onlyDept,
                  decoration: const InputDecoration(labelText: 'Access'),
                  items: [
                    const DropdownMenuItem(value: '', child: Text('All departments')),
                    ...deptOpts.map((d) => DropdownMenuItem(value: d, child: Text('$d only'))),
                  ],
                  onChanged: (v) => widget.onDept(v ?? ''),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: widget.onToggleActive,
                child: Text(widget.room.active ? 'Hide' : 'Show'),
              ),
              const SizedBox(width: 6),
              _ConfirmButton(label: 'Remove', onConfirmed: widget.onRemove),
            ],
          ),
        ],
      ),
    );
  }
}

class _ConfirmButton extends StatefulWidget {
  final String label;
  final VoidCallback onConfirmed;
  final bool isDanger;
  const _ConfirmButton({
    required this.label,
    required this.onConfirmed,
    this.isDanger = true,
  });

  @override
  State<_ConfirmButton> createState() => _ConfirmButtonState();
}

class _ConfirmButtonState extends State<_ConfirmButton> {
  bool _armed = false;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: () {
        if (_armed) {
          setState(() => _armed = false);
          widget.onConfirmed();
        } else {
          setState(() => _armed = true);
          Future.delayed(const Duration(seconds: 3), () {
            if (mounted && _armed) setState(() => _armed = false);
          });
        }
      },
      style: OutlinedButton.styleFrom(
        foregroundColor: widget.isDanger ? AppColors.badFg : AppColors.ink,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        minimumSize: Size.zero,
      ),
      child: Text(_armed ? 'Confirm?' : widget.label, style: const TextStyle(fontSize: 12)),
    );
  }
}
