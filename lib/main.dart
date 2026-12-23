import 'package:flutter/material.dart';
import 'screens/admin_screen.dart';
import 'screens/approvals_screen.dart';
import 'screens/gate_screen.dart';
import 'screens/requests_screen.dart';
import 'screens/schedule_screen.dart';
import 'services/app_state.dart';
import 'theme/app_theme.dart';
import 'widgets/header_banner.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MadrasahBookingApp());
}

class MadrasahBookingApp extends StatefulWidget {
  const MadrasahBookingApp({super.key});

  @override
  State<MadrasahBookingApp> createState() => _MadrasahBookingAppState();
}

class _MadrasahBookingAppState extends State<MadrasahBookingApp> {
  final AppState _state = AppState();

  @override
  void initState() {
    super.initState();
    _state.init();
  }

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Madrasah Hamidiyah Meeting Room Booking App',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: AnimatedBuilder(
        animation: _state,
        builder: (context, _) {
          return Scaffold(
            body: SafeArea(
              child: !_state.initialized
                  ? const Center(child: CircularProgressIndicator())
                  : RefreshIndicator(
                      onRefresh: () => _state.refreshState(),
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 48),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1180),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                HeaderBanner(state: _state),
                                if (_state.errorMessage != null) ...[
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppColors.waitBg,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      _state.errorMessage!,
                                      style: const TextStyle(color: AppColors.waitFg, fontSize: 13),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 14),
                                if (!_state.isSignedIn)
                                  GateScreen(state: _state)
                                else ...[
                                  SectionTabs(state: _state),
                                  const SizedBox(height: 16),
                                  if (_state.tabIndex == 0)
                                    ScheduleScreen(state: _state)
                                  else if (_state.tabIndex == 1)
                                    RequestsScreen(state: _state)
                                  else if (_state.tabIndex == 2)
                                    ApprovalsScreen(state: _state)
                                  else
                                    AdminScreen(state: _state),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          );
        },
      ),
    );
  }
}
