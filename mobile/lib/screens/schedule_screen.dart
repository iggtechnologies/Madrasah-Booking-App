import 'package:flutter/material.dart';
import '../models/booking_models.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/date_time_utils.dart';
import '../widgets/booking_dialog.dart';
import '../widgets/detail_dialog.dart';
import '../widgets/floor_plan_card.dart';

class ScheduleScreen extends StatelessWidget {
  final AppState state;
  const ScheduleScreen({super.key, required this.state});

  void _toast(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _pickDate(BuildContext context) async {
    final init = pd(state.selectedDate);
    final picked = await showDatePicker(
      context: context,
      initialDate: init,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      state.setDate(ds(picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final date = state.selectedDate;
    final td = todayStr();
    final rooms = state.activeRooms;
    final sl = state.slots;
    final wholeDayBlocked = state.isWholeDayBlocked(date);

    // Week strip Monday..Sunday
    final dObj = pd(date);
    final mon = addDays(date, -((jsDow(dObj) + 6) % 7));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top navigation bar
        Wrap(
          spacing: 6,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '${fmtDate(date)}${date == td ? ' · Today' : ''}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(width: 8),
            _navBtn('‹ Week', () => state.setDate(addDays(date, -7))),
            _navBtn('‹', () => state.setDate(addDays(date, -1))),
            OutlinedButton.icon(
              onPressed: () => _pickDate(context),
              icon: const Icon(Icons.calendar_today, size: 14),
              label: Text(date, style: const TextStyle(fontSize: 12)),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                minimumSize: Size.zero,
              ),
            ),
            _navBtn('›', () => state.setDate(addDays(date, 1))),
            _navBtn('Week ›', () => state.setDate(addDays(date, 7))),
            _navBtn('Today', () => state.setDate(td)),
          ],
        ),
        const SizedBox(height: 12),

        // 7-day week selector
        Row(
          children: List.generate(7, (i) {
            final d = addDays(mon, i);
            final dt = pd(d);
            final count = state.itemsOn(d).length;
            final blk = state.isWholeDayBlocked(d);
            final on = d == date;
            final isToday = d == td;

            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: i < 6 ? 5 : 0),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => state.setDate(d),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                    decoration: BoxDecoration(
                      color: on
                          ? AppColors.brand
                          : blk
                              ? AppColors.blkBg
                              : AppColors.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: on ? AppColors.brand : AppColors.line,
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          dowShort[jsDow(dt)].toUpperCase(),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: on ? AppColors.brandInk : AppColors.muted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${dt.day}',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: on ? AppColors.brandInk : AppColors.ink,
                            decoration: isToday ? TextDecoration.underline : null,
                            decorationColor: on ? AppColors.brandInk : AppColors.brand,
                            decorationThickness: 2.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          blk
                              ? 'Blocked'
                              : count > 0
                                  ? '$count ${count == 1 ? 'entry' : 'entries'}'
                                  : 'Open',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            color: on ? AppColors.brandInk : AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 12),

        // Status Legend
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            _legendItem('Free', Colors.transparent, dashed: true),
            _legendItem('Awaiting admin', AppColors.waitBg),
            _legendItem('Awaiting department head', AppColors.wait2Bg),
            _legendItem('Booked', AppColors.okBg),
            _legendItem('Reserved by admin', AppColors.resBg),
            _legendItem('Blocked', AppColors.blkBg),
          ],
        ),
        const SizedBox(height: 12),

        // Conditioned on day not being whole-day blocked
        if (wholeDayBlocked) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Icon(Icons.block, color: AppColors.blkFg, size: 32),
                  const SizedBox(height: 8),
                  Text(
                    '${fmtDate(date)} is blocked',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    state.dayBlock(date, rooms.first.id)?.reason.isNotEmpty == true
                        ? state.dayBlock(date, rooms.first.id)!.reason
                        : 'All rooms are blocked for this day by an admin.',
                    style: const TextStyle(color: AppColors.muted),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ] else ...[
          if (rooms.isEmpty || sl.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Text(
                  '${rooms.isEmpty ? 'No rooms yet. ' : 'No time slots yet. '}${state.isAdmin ? 'Add them in the Admin tab.' : 'An admin needs to set them up.'}',
                  style: const TextStyle(color: AppColors.muted),
                ),
              ),
            )
          else ...[
            if (date.compareTo(state.cutoffDate) < 0)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  'Bookings older than 90 days are not shown here.',
                  style: TextStyle(color: AppColors.muted),
                ),
              ),
            _buildGrid(context, date, td, rooms, sl),
          ],

          // Second floor plan card
          if (rooms.any((r) => r.map.length >= 3)) ...[
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Where the rooms are (second floor)',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          'Tap a marked room to book it.',
                          style: TextStyle(color: AppColors.muted, fontSize: 12),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    FloorPlanView(
                      rooms: rooms,
                      onTapRoom: (r) {
                        if (!state.canUseRoom(r)) {
                          _toast(context, '${r.name} can only be booked by ${r.onlyDept}.');
                          return;
                        }
                        if (date.compareTo(td) < 0) {
                          _toast(context, 'Choose today or a later day to book ${r.name}.');
                          return;
                        }
                        showBookingDialog(context, state, roomId: r.id, date: date);
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }

  Widget _navBtn(String label, VoidCallback onTap) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        minimumSize: Size.zero,
      ),
      child: Text(label, style: const TextStyle(fontSize: 12)),
    );
  }

  Widget _legendItem(String label, Color bg, {bool dashed = false}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: dashed ? AppColors.muted : AppColors.line,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
      ],
    );
  }

  Widget _buildGrid(
    BuildContext context,
    String date,
    String td,
    List<RoomModel> rooms,
    List<TimeSlot> sl,
  ) {
    final items = state.itemsOn(date);
    final now = DateTime.now();
    final nowM = now.hour * 60 + now.minute;
    const timeColW = 86.0;
    const roomColW = 148.0;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Sticky Time Column
            SizedBox(
              width: timeColW,
              child: Column(
                children: [
                  Container(
                    height: 58,
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: const BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: AppColors.line),
                        right: BorderSide(color: AppColors.line),
                      ),
                    ),
                    child: const Text(
                      'Time',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                  ),
                  ...sl.map(
                    (s) => Container(
                      height: 62,
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: AppColors.line),
                          right: BorderSide(color: AppColors.line),
                        ),
                      ),
                      child: Text(
                        '${fmtT(s.start)}\n${fmtT(s.end)}',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
                          fontFamily: 'monospace',
                          height: 1.3,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Horizontally scrollable Room columns
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: rooms.length * roomColW,
                  child: Column(
                    children: [
                      // Header row
                      Row(
                        children: rooms.map((r) {
                          return Container(
                            width: roomColW,
                            height: 58,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: const BoxDecoration(
                              border: Border(
                                bottom: BorderSide(color: AppColors.line),
                                right: BorderSide(color: AppColors.line),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  r.name,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${r.capacity > 0 ? 'Seats ${r.capacity}' : 'Capacity not set'}${r.onlyDept.isNotEmpty ? ' · ${r.onlyDept} only' : ''}',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: AppColors.muted, fontSize: 11),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),

                      // Slot rows
                      ...sl.map((s) {
                        final a = mins(s.start);
                        final b = mins(s.end);
                        return Row(
                          children: rooms.map((r) {
                            return Container(
                              width: roomColW,
                              height: 62,
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: AppColors.line),
                                  right: BorderSide(color: AppColors.line),
                                ),
                              ),
                              child: _buildCell(context, date, td, nowM, a, b, s, r, items),
                            );
                          }).toList(),
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCell(
    BuildContext context,
    String date,
    String td,
    int nowM,
    int a,
    int b,
    TimeSlot s,
    RoomModel r,
    List<BookingEntry> items,
  ) {
    final blk = state.dayBlock(date, r.id, a, b);
    if (blk != null) {
      return InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => _toast(
          context,
          'Blocked${blk.reason.isNotEmpty ? ': ${blk.reason}' : ' by admin'}',
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.blkBg,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'BLOCKED',
                style: TextStyle(color: AppColors.blkFg, fontSize: 10, fontWeight: FontWeight.w700),
              ),
              Text(
                blk.reason.isNotEmpty ? blk.reason : 'All day',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.blkFg, fontSize: 11),
              ),
            ],
          ),
        ),
      );
    }

    final hits = items
        .where((i) => (i.room == r.id || i.room == 'all') && overlap(a, b, mins(i.start), mins(i.end)))
        .toList();
    if (hits.isNotEmpty) {
      const order = ['blocked', 'reserved', 'approved', 'pending_head', 'pending_admin'];
      hits.sort((x, y) => order.indexOf(x.state).compareTo(order.indexOf(y.state)));
      final it = hits.first;
      final fg = AppColors.statusFg(it.state);
      final bg = AppColors.statusBg(it.state);
      final sub = it.kind == 'booking'
          ? [it.dept, it.reason.isNotEmpty ? it.reason : it.title].where((x) => x.isNotEmpty).join(' · ')
          : (it.title.isNotEmpty ? it.title : it.reason);

      return InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => showDetailDialog(context, state, it.id),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                (stateLabels[it.state] ?? it.state).toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: fg, fontSize: 10, fontWeight: FontWeight.w700),
              ),
              if (sub.isNotEmpty)
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: fg, fontSize: 11),
                ),
            ],
          ),
        ),
      );
    }

    final past = date.compareTo(td) < 0 || (date == td && b <= nowM);
    if (past) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        alignment: Alignment.centerLeft,
        child: Text(
          'PAST',
          style: TextStyle(
            color: AppColors.muted.withValues(alpha: 0.45),
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }

    final ok = state.canUseRoom(r);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: ok
          ? () => showBookingDialog(
                context,
                state,
                roomId: r.id,
                date: date,
                start: s.start,
                end: s.end,
              )
          : () => _toast(context, '${r.name} can only be booked by ${r.onlyDept}.'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'FREE',
              style: TextStyle(color: AppColors.muted, fontSize: 10, fontWeight: FontWeight.w700),
            ),
            Text(
              ok ? 'Book this slot' : '${r.onlyDept} only',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.muted, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
