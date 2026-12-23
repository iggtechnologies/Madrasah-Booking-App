import 'package:flutter/material.dart';
import '../models/booking_models.dart';
import '../services/api_service.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/date_time_utils.dart';

Future<void> showDetailDialog(
  BuildContext context,
  AppState state,
  String itemId,
) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => _DetailDialog(state: state, itemId: itemId),
  );
}

class _DetailDialog extends StatefulWidget {
  final AppState state;
  final String itemId;

  const _DetailDialog({required this.state, required this.itemId});

  @override
  State<_DetailDialog> createState() => _DetailDialogState();
}

class _DetailDialogState extends State<_DetailDialog> {
  final _noteCtrl = TextEditingController();
  String _err = '';
  bool _busy = false;
  bool _confirmCancel = false;
  bool _confirmRemove = false;

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _decide(BookingEntry it, bool approve) async {
    final note = _noteCtrl.text.trim();
    if (!approve && note.isEmpty) {
      setState(() => _err = 'Write a short note so the requester knows why.');
      return;
    }
    setState(() {
      _busy = true;
      _err = '';
    });
    try {
      await widget.state.api.decideEntry(it.id, approve, note);
      await widget.state.refreshState(silent: true);
      if (mounted) {
        _noteCtrl.clear();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              !approve
                  ? 'Request rejected'
                  : it.status == 'pending_admin'
                      ? 'Approved. Sent to the department head.'
                      : 'Approved. The room is booked.',
            ),
          ),
        );
        Navigator.of(context).pop();
      }
    } on ApiException catch (e) {
      setState(() => _err = e.message);
    } catch (_) {
      setState(() => _err = "Couldn't reach the booking server.");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancelBooking(BookingEntry it) async {
    if (!_confirmCancel) {
      setState(() => _confirmCancel = true);
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.state.api.cancelEntry(it.id);
      await widget.state.refreshState(silent: true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Booking cancelled')),
        );
        Navigator.of(context).pop();
      }
    } on ApiException catch (e) {
      setState(() => _err = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removeEntry(BookingEntry it) async {
    if (!_confirmRemove) {
      setState(() => _confirmRemove = true);
      return;
    }
    setState(() => _busy = true);
    try {
      if (it.src == 'csv' && it.schedId != null && it.csvIdx != null) {
        await widget.state.api.deleteScheduleRow(it.schedId!, it.csvIdx!);
      } else {
        await widget.state.api.deleteEntry(it.id);
      }
      await widget.state.refreshState(silent: true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Removed')),
        );
        Navigator.of(context).pop();
      }
    } on ApiException catch (e) {
      setState(() => _err = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.state.findItem(widget.itemId);
    if (it == null) {
      return AlertDialog(
        content: const Text('Entry no longer exists.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close')),
        ],
      );
    }

    final st = it.state;
    final adm = widget.state.isAdmin;
    final canAct = it.src == 'entry' && widget.state.canAct(it);
    final canCancel = it.src == 'entry' &&
        it.kind == 'booking' &&
        AppState.activeStatuses.contains(it.status) &&
        (adm || it.by == widget.state.myIts);
    final canRemoveNonBooking = it.src == 'entry' && it.kind != 'booking' && adm;
    final canRemoveCsv = it.src == 'csv' && adm;

    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.line),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.state.roomName(it.room),
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.statusBg(st),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      (stateLabels[st] ?? st).toUpperCase(),
                      style: TextStyle(
                        color: AppColors.statusFg(st),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _factRow('When', '${fmtDate(it.date)}, ${fmtT(it.start)} to ${fmtT(it.end)}'),
              if (it.kind == 'booking') ...[
                _factRow('Reason', it.reason.isNotEmpty ? it.reason : it.title),
                if (it.dept.isNotEmpty) _factRow('Department', it.dept),
                if (it.people > 0) _factRow('People', '${it.people}'),
              ] else
                _factRow('Label', it.title.isNotEmpty ? it.title : it.reason),
              if (it.src == 'csv')
                _factRow(
                  'Source',
                  'Schedule "${it.schedName ?? 'CSV'}", loaded by ${widget.state.nameOf(it.by)}',
                )
              else
                _factRow(
                  it.kind == 'booking' ? 'Requested by' : 'Set by',
                  '${widget.state.nameOf(it.by)}${it.at > 0 ? ' · ${fmtStamp(it.at)}' : ''}',
                ),
              if (it.kind == 'booking' && it.src == 'entry') ...[
                const Divider(height: 22),
                _buildSteps(it),
              ],
              if (canAct) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _noteCtrl,
                  maxLines: 2,
                  maxLength: 300,
                  decoration: const InputDecoration(
                    labelText: 'Note (required when rejecting)',
                    counterText: '',
                  ),
                ),
              ],
              if (_err.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(_err, style: const TextStyle(color: AppColors.badFg, fontSize: 13)),
              ],
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (canCancel)
                    OutlinedButton(
                      onPressed: _busy ? null : () => _cancelBooking(it),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _confirmCancel ? AppColors.badFg : AppColors.ink,
                      ),
                      child: Text(_confirmCancel ? 'Confirm?' : 'Cancel booking'),
                    ),
                  if (canRemoveNonBooking)
                    OutlinedButton(
                      onPressed: _busy ? null : () => _removeEntry(it),
                      child: Text(
                        _confirmRemove
                            ? 'Confirm?'
                            : (it.kind == 'reserved' ? 'Remove reservation' : 'Remove block'),
                      ),
                    ),
                  if (canRemoveCsv)
                    OutlinedButton(
                      onPressed: _busy ? null : () => _removeEntry(it),
                      child: Text(_confirmRemove ? 'Confirm?' : 'Remove this row'),
                    ),
                  if (canAct) ...[
                    OutlinedButton(
                      onPressed: _busy ? null : () => _decide(it, false),
                      style: OutlinedButton.styleFrom(foregroundColor: AppColors.badFg),
                      child: const Text('Reject'),
                    ),
                    ElevatedButton(
                      onPressed: _busy ? null : () => _decide(it, true),
                      child: Text(
                        it.status == 'pending_admin'
                            ? 'Approve as admin'
                            : (widget.state.moizExists
                                ? 'Approve (2nd factor · Moiz Ghadiali)'
                                : 'Approve as department head'),
                      ),
                    ),
                  ],
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Close'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _factRow(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 105,
            child: Text(k, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
          ),
          Expanded(
            child: Text(v, style: const TextStyle(fontSize: 13)),
          ),
        ],
      ),
    );
  }

  Widget _buildSteps(BookingEntry it) {
    final rej = it.status == 'rejected';
    final cancelled = it.status == 'cancelled';
    final heads = widget.state.headsOf(it.dept);

    Widget step(String n, String cls, String title, String? sub) {
      Color bg = Colors.transparent;
      Color border = AppColors.line;
      Color fg = AppColors.muted;
      String icon = n;
      if (cls == 'done') {
        bg = AppColors.okBg;
        border = AppColors.okFg;
        fg = AppColors.okFg;
        icon = '✓';
      } else if (cls == 'now') {
        bg = AppColors.waitBg;
        border = AppColors.waitFg;
        fg = AppColors.waitFg;
      } else if (cls == 'bad') {
        bg = AppColors.badBg;
        border = AppColors.badFg;
        fg = AppColors.badFg;
        icon = '×';
      }
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: bg,
                shape: BoxShape.circle,
                border: Border.all(color: border, width: 1.5),
              ),
              child: Text(icon, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  if (sub != null && sub.isNotEmpty)
                    Text(sub, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        step('1', 'done', 'Requested', '${widget.state.nameOf(it.by)} · ${fmtStamp(it.at)}'),
        if (rej && it.rejStage == 'admin')
          step(
            '2',
            'bad',
            'Rejected by admin',
            '${widget.state.nameOf(it.rejBy)} · ${fmtStamp(it.rejAt)}${it.rejNote?.isNotEmpty == true ? ' · ${it.rejNote}' : ''}',
          )
        else
          step(
            '2',
            it.adminBy != null ? 'done' : (it.status == 'pending_admin' ? 'now' : ''),
            'Admin approval',
            it.adminBy != null
                ? '${widget.state.nameOf(it.adminBy)} · ${fmtStamp(it.adminAt)}${it.adminNote?.isNotEmpty == true ? ' · ${it.adminNote}' : ''}'
                : (it.status == 'pending_admin' ? 'Waiting' : null),
          ),
        if (rej && it.rejStage == 'head')
          step(
            '3',
            'bad',
            'Rejected by department head',
            '${widget.state.nameOf(it.rejBy)} · ${fmtStamp(it.rejAt)}${it.rejNote?.isNotEmpty == true ? ' · ${it.rejNote}' : ''}',
          )
        else
          step(
            '3',
            it.headBy != null ? 'done' : (it.status == 'pending_head' ? 'now' : ''),
            widget.state.moizExists
                ? 'Second approval (Moiz Ghadiali)'
                : 'Department head approval${it.dept.isNotEmpty ? ' (${it.dept})' : ''}',
            it.headBy != null
                ? '${widget.state.nameOf(it.headBy)} · ${fmtStamp(it.headAt)}${it.headNote?.isNotEmpty == true ? ' · ${it.headNote}' : ''}'
                : (it.status == 'pending_head'
                    ? (widget.state.moizExists
                        ? 'Waiting for Moiz Ghadiali'
                        : 'Waiting for ${heads.isNotEmpty ? heads.map((r) => r.name).join(', ') : 'an admin, as this department has no head'}')
                    : null),
          ),
        if (cancelled)
          step('4', 'bad', 'Cancelled', '${widget.state.nameOf(it.cancelBy)} · ${fmtStamp(it.cancelAt)}'),
      ],
    );
  }
}
