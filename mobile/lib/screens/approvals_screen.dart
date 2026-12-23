import 'package:flutter/material.dart';
import '../models/booking_models.dart';
import '../services/api_service.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/date_time_utils.dart';
import '../widgets/detail_dialog.dart';

class ApprovalsScreen extends StatelessWidget {
  final AppState state;
  const ApprovalsScreen({super.key, required this.state});

  Future<void> _quickApprove(BuildContext context, BookingEntry e) async {
    try {
      await state.api.decideEntry(e.id, true, '');
      await state.refreshState(silent: true);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e.status == 'pending_admin'
                  ? 'Approved. Sent to the department head.'
                  : 'Approved. The room is booked.',
            ),
          ),
        );
      }
    } on ApiException catch (err) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!state.isAdmin && !state.isHead && !state.isMoizGhadiali) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Text(
            'Approvals are given by admins and department heads. You will see requests here if you are made one.',
            style: TextStyle(color: AppColors.muted),
          ),
        ),
      );
    }

    final list = state.entries.where(state.canAct).toList()
      ..sort((a, b) {
        final dc = a.date.compareTo(b.date);
        return dc != 0 ? dc : mins(a.start).compareTo(mins(b.start));
      });

    if (list.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Text(
            'Nothing is waiting for your approval.',
            style: TextStyle(color: AppColors.muted),
          ),
        ),
      );
    }

    return Column(
      children: list.map((e) {
        final st = e.state;
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 155,
                  child: Text(
                    '${fmtDate(e.date)}\n${fmtT(e.start)} to ${fmtT(e.end)}',
                    style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                  ),
                ),
                SizedBox(
                  width: 240,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${state.roomName(e.room)}${e.dept.isNotEmpty ? ' · ${e.dept}' : ''}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '${e.reason.isNotEmpty ? e.reason : e.title}${e.people > 0 ? ' · ${e.people} people' : ''} · requested by ${state.nameOf(e.by)}',
                        style: const TextStyle(color: AppColors.muted, fontSize: 12),
                      ),
                    ],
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
                ElevatedButton(
                  onPressed: () => _quickApprove(context, e),
                  child: Text(e.status == 'pending_admin' ? 'Approve as admin' : 'Approve as head'),
                ),
                OutlinedButton(
                  onPressed: () => showDetailDialog(context, state, e.id),
                  child: const Text('Review'),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
