import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';

class HeaderBanner extends StatelessWidget {
  final AppState state;
  const HeaderBanner({super.key, required this.state});

  String get _roleText {
    if (!state.isSignedIn) return 'Not signed in';
    final prefix = state.myName.isNotEmpty ? '${state.myName} · ' : '';
    if (state.isAdmin) return '${prefix}ADMIN';
    if (state.isHead) return '${prefix}HEAD · ${state.myDept.toUpperCase()}';
    return '${prefix}COORDINATOR${state.myDept.isNotEmpty ? ' · ${state.myDept.toUpperCase()}' : ''}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.wood, AppColors.woodDeep],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.gold, width: 1.2),
      ),
      padding: const EdgeInsets.all(4),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.gold, width: 1),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: Colors.black38, blurRadius: 8, offset: Offset(0, 2))],
                  ),
                  child: ClipOval(
                    child: SvgPicture.asset('assets/logo.svg', fit: BoxFit.cover),
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Madrasah Hamidiyah Meeting Room Booking App',
                        style: TextStyle(
                          color: AppColors.gold,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          height: 1.15,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Pick a free slot to request a room. An admin approves first, then your department head.',
                        style: TextStyle(
                          color: AppColors.headerSubtitle,
                          fontSize: 12,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (state.isSignedIn) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppColors.gold),
                    ),
                    child: Text(
                      _roleText,
                      style: const TextStyle(
                        color: AppColors.gold,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ),
                  OutlinedButton(
                    onPressed: () => state.signOut(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.gold,
                      backgroundColor: Colors.transparent,
                      side: const BorderSide(color: AppColors.gold),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('Sign out', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class SectionTabs extends StatelessWidget {
  final AppState state;
  const SectionTabs({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final pending = state.pendingApprovalsCount;
    final tabs = <({int idx, String label, int badge})>[
      (idx: 0, label: 'Schedule', badge: 0),
      (idx: 1, label: 'My requests', badge: 0),
      (idx: 2, label: 'Approvals', badge: pending),
      if (state.isAdmin) (idx: 3, label: 'Admin', badge: 0),
    ];

    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: tabs.map((t) {
            final on = state.tabIndex == t.idx;
            return InkWell(
              onTap: () => state.setTab(t.idx),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: on ? AppColors.brand : Colors.transparent,
                      width: 3,
                    ),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      t.label,
                      style: TextStyle(
                        color: on ? AppColors.ink : AppColors.muted,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    if (t.badge > 0) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.waitBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${t.badge}',
                          style: const TextStyle(
                            color: AppColors.waitFg,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}
