import 'package:flutter/material.dart';
import '../models/booking_models.dart';
import '../services/api_service.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/date_time_utils.dart';
import 'floor_plan_card.dart';

Future<void> showBookingDialog(
  BuildContext context,
  AppState state, {
  String? roomId,
  String? date,
  String? start,
  String? end,
}) async {
  final rooms = state.activeRooms.where(state.canUseRoom).toList();
  final sl = state.slots;
  if (rooms.isEmpty || sl.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No available rooms or time slots configured.')),
    );
    return;
  }

  await showDialog<void>(
    context: context,
    builder: (ctx) => _BookingDialog(
      state: state,
      rooms: rooms,
      slots: sl,
      initialRoomId: roomId,
      initialDate: date,
      initialStart: start,
      initialEnd: end,
    ),
  );
}

class _BookingDialog extends StatefulWidget {
  final AppState state;
  final List<RoomModel> rooms;
  final List<TimeSlot> slots;
  final String? initialRoomId;
  final String? initialDate;
  final String? initialStart;
  final String? initialEnd;

  const _BookingDialog({
    required this.state,
    required this.rooms,
    required this.slots,
    this.initialRoomId,
    this.initialDate,
    this.initialStart,
    this.initialEnd,
  });

  @override
  State<_BookingDialog> createState() => _BookingDialogState();
}

class _BookingDialogState extends State<_BookingDialog> {
  String _kind = 'booking';
  late String _roomId;
  late String _date;
  late String _start;
  late String _end;
  late String _dept;
  final _peopleCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  String _err = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _roomId = widget.rooms.any((r) => r.id == widget.initialRoomId)
        ? widget.initialRoomId!
        : widget.rooms.first.id;
    final td = todayStr();
    _date = (widget.initialDate != null && widget.initialDate!.compareTo(td) >= 0)
        ? widget.initialDate!
        : td;
    _start = widget.slots.any((s) => s.start == widget.initialStart)
        ? widget.initialStart!
        : widget.slots.first.start;
    final endOpts = _endOptions();
    _end = (widget.initialEnd != null && endOpts.any((s) => s.end == widget.initialEnd))
        ? widget.initialEnd!
        : endOpts.first.end;

    final dp = widget.state.depts;
    final mine = widget.state.myDept;
    if (mine.isNotEmpty && dp.contains(mine)) {
      _dept = mine;
    } else if (dp.isNotEmpty) {
      _dept = dp.first;
    } else {
      _dept = '';
    }
  }

  @override
  void dispose() {
    _peopleCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  List<TimeSlot> _endOptions() {
    final s = mins(_start);
    final opts = widget.slots.where((x) => mins(x.start) >= s).toList();
    return opts.isNotEmpty ? opts : [widget.slots.last];
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final init = pd(_date);
    final picked = await showDatePicker(
      context: context,
      initialDate: init.isBefore(DateTime(now.year, now.month, now.day)) ? now : init,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null) {
      setState(() => _date = ds(picked));
    }
  }

  Future<void> _submit() async {
    final isBooking = _kind == 'booking';
    final room = widget.rooms.firstWhere((r) => r.id == _roomId);
    final reason = _reasonCtrl.text.trim();
    final people = int.tryParse(_peopleCtrl.text.trim()) ?? 0;

    if (mins(_end) <= mins(_start)) {
      setState(() => _err = 'Choose a start and an end time.');
      return;
    }
    if (reason.isEmpty) {
      setState(() => _err = isBooking ? 'Give a reason for the meeting.' : 'Give a short label.');
      return;
    }
    if (isBooking) {
      if (room.onlyDept.isNotEmpty && _dept != room.onlyDept) {
        setState(() => _err = '${room.name} can only be booked by ${room.onlyDept}.');
        return;
      }
      if (_dept.isEmpty) {
        setState(() => _err = 'An admin needs to add a department before requests can be sent.');
        return;
      }
      if (people < 1) {
        setState(() => _err = 'Enter the number of people.');
        return;
      }
      if (room.capacity > 0 && people > room.capacity) {
        setState(() => _err = '${room.name} seats ${room.capacity}. Choose a larger room or fewer people.');
        return;
      }
    }

    setState(() {
      _busy = true;
      _err = '';
    });

    try {
      await widget.state.api.createEntry(
        kind: widget.state.isAdmin ? _kind : 'booking',
        room: _roomId,
        date: _date,
        start: _start,
        end: _end,
        reason: reason,
        dept: isBooking ? _dept : '',
        people: isBooking ? people : 0,
      );
      widget.state.setDate(_date);
      await widget.state.refreshState(silent: true);
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _kind == 'booking'
                  ? (widget.state.isAdmin
                      ? 'Room booked (no approval required).'
                      : 'Request sent. It now waits for the admin.')
                  : _kind == 'reserved'
                      ? 'Room reserved.'
                      : 'Slot blocked.',
            ),
          ),
        );
      }
    } on ApiException catch (e) {
      setState(() => _err = e.message);
    } catch (_) {
      setState(() => _err = "Couldn't reach the booking server.");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBooking = _kind == 'booking';
    final endOpts = _endOptions();
    if (!endOpts.any((x) => x.end == _end)) {
      _end = endOpts.first.end;
    }
    final dp = widget.state.depts;
    final selectedRoom = widget.rooms.firstWhere((r) => r.id == _roomId);
    final hasPlan = selectedRoom.map.length >= 3;

    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.line),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _kind == 'booking'
                    ? 'Request a room'
                    : _kind == 'reserved'
                        ? 'Reserve a room'
                        : 'Block a room',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              if (widget.state.isAdmin) ...[
                DropdownButtonFormField<String>(
                  initialValue: _kind,
                  decoration: const InputDecoration(labelText: 'Type'),
                  items: const [
                    DropdownMenuItem(value: 'booking', child: Text('Book room (admin, no approval)')),
                    DropdownMenuItem(value: 'reserved', child: Text('Reserve (admin, no approval)')),
                    DropdownMenuItem(value: 'blocked', child: Text('Block (admin, no approval)')),
                  ],
                  onChanged: (v) => setState(() => _kind = v ?? 'booking'),
                ),
                const SizedBox(height: 10),
              ],
              DropdownButtonFormField<String>(
                initialValue: _roomId,
                decoration: const InputDecoration(labelText: 'Room'),
                items: widget.rooms
                    .map(
                      (r) => DropdownMenuItem(
                        value: r.id,
                        child: Text(
                          '${r.name}${r.capacity > 0 ? ' (seats ${r.capacity})' : ''}${r.onlyDept.isNotEmpty ? ' · ${r.onlyDept} only' : ''}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _roomId = v);
                },
              ),
              const SizedBox(height: 10),
              InkWell(
                onTap: _pickDate,
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Day',
                    suffixIcon: Icon(Icons.calendar_today, size: 18),
                  ),
                  child: Text(fmtDate(_date)),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _start,
                      decoration: const InputDecoration(labelText: 'From'),
                      items: widget.slots
                          .map((s) => DropdownMenuItem(value: s.start, child: Text(fmtT(s.start))))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setState(() {
                            _start = v;
                            final eo = _endOptions();
                            if (!eo.any((x) => x.end == _end)) _end = eo.first.end;
                          });
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _end,
                      decoration: const InputDecoration(labelText: 'Until'),
                      items: endOpts
                          .map((s) => DropdownMenuItem(value: s.end, child: Text(fmtT(s.end))))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _end = v);
                      },
                    ),
                  ),
                ],
              ),
              if (isBooking) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: DropdownButtonFormField<String>(
                        initialValue: dp.contains(_dept) ? _dept : null,
                        decoration: const InputDecoration(labelText: 'Department'),
                        items: (dp.isNotEmpty ? dp : [''])
                            .map(
                              (d) => DropdownMenuItem(
                                value: d,
                                child: Text(d.isEmpty ? 'No departments set up yet' : d),
                              ),
                            )
                            .toList(),
                        onChanged: (!widget.state.isAdmin && widget.state.myDept.isNotEmpty && dp.contains(widget.state.myDept))
                            ? null
                            : (v) => setState(() => _dept = v ?? ''),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _peopleCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'People'),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: _reasonCtrl,
                maxLines: 2,
                maxLength: 300,
                decoration: InputDecoration(
                  labelText: isBooking ? 'Reason for the meeting' : 'Label shown on the schedule',
                  counterText: '',
                ),
              ),
              if (hasPlan) ...[
                const SizedBox(height: 10),
                FloorPlanView(
                  rooms: widget.state.activeRooms,
                  selectedRoomId: _roomId,
                  onTapRoom: (r) {
                    if (widget.rooms.any((x) => x.id == r.id)) {
                      setState(() => _roomId = r.id);
                    }
                  },
                ),
              ],
              if (_err.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(_err, style: const TextStyle(color: AppColors.badFg, fontSize: 13)),
              ],
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: _busy ? null : () => Navigator.of(context).pop(),
                    child: const Text('Close'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            _kind == 'booking'
                                ? 'Send request'
                                : _kind == 'reserved'
                                    ? 'Reserve'
                                    : 'Block',
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
