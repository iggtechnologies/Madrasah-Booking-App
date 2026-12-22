import 'package:flutter/material.dart';
import '../models/booking_models.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/date_time_utils.dart';
import '../widgets/detail_dialog.dart';

class RequestsScreen extends StatelessWidget {
  final AppState state;
  const RequestsScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final mine = state.entries
        .where((e) => e.kind == 'booking' && e.by == state.myIts)
        .toList()
      ..sort((a, b) {
        final dc = b.date.compareTo(a.date);
        return dc != 0 ? dc : mins(a.start).compareTo(mins(b.start));
      });

    if (mine.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Text(
            'You have no requests yet. Pick a free slot in the schedule to make one.',
            style: TextStyle(color: AppColors.muted),
          ),
        ),
      );
    }

    return Column(
      children: mine.map((e) => _entryCard(context, e)).toList(),
    );
  }

  Widget _entryCard(BuildContext context, BookingEntry e) {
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
            OutlinedButton(
              onPressed: () => showDetailDialog(context, state, e.id),
              child: const Text('View'),
            ),
          ],
        ),
      ),
    );
  }
}
