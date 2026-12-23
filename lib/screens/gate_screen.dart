import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';

class GateScreen extends StatefulWidget {
  final AppState state;
  const GateScreen({super.key, required this.state});

  @override
  State<GateScreen> createState() => _GateScreenState();
}

class _GateScreenState extends State<GateScreen> {
  final _itsCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();

  bool _busy = false;
  bool _setupMode = false;
  bool _showServer = false;
  String? _invitedName;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _urlCtrl.text = widget.state.api.baseUrl;
  }

  @override
  void dispose() {
    _itsCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final its = _itsCtrl.text.trim();
    final pw = _passCtrl.text;
    if (!RegExp(r'^\d{8}$').hasMatch(its)) {
      setState(() => _error = 'Enter your 8-digit ITS number.');
      return;
    }

    setState(() {
      _busy = true;
      _error = '';
    });

    try {
      if (_setupMode) {
        if (pw.length < 6) {
          setState(() {
            _busy = false;
            _error = 'Password must be at least 6 characters.';
          });
          return;
        }
        if (pw != _confirmCtrl.text) {
          setState(() {
            _busy = false;
            _error = 'Passwords do not match.';
          });
          return;
        }
        await widget.state.setupPassword(its, pw);
      } else {
        if (pw.isEmpty) {
          // Check if first-time setup is needed
          final check = await widget.state.api.checkIts(its);
          if (check['needsPasswordSetup'] == true) {
            setState(() {
              _setupMode = true;
              _invitedName = check['name']?.toString();
              _busy = false;
              _error = '';
            });
            return;
          }
          setState(() {
            _busy = false;
            _error = 'Enter your password.';
          });
          return;
        }
        await widget.state.login(its, pw);
      }
    } on ApiException catch (e) {
      if (e.code == 'NEEDS_SETUP') {
        setState(() {
          _setupMode = true;
          _error = 'First-time login: set a personal password (at least 6 characters).';
        });
      } else {
        setState(() => _error = e.message);
      }
    } catch (_) {
      setState(() => _error = 'Could not reach server at ${widget.state.api.baseUrl}.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _setupMode ? 'Set your password' : 'Sign in with your ITS',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  _setupMode
                      ? 'Welcome${_invitedName != null ? ', $_invitedName' : ''}. Create a password for your account.'
                      : 'Only people on the access list can use this app. Your user name is your ITS number.',
                  style: const TextStyle(color: AppColors.muted, fontSize: 13),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _itsCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 8,
                  decoration: const InputDecoration(
                    labelText: 'ITS number',
                    counterText: '',
                  ),
                  onChanged: (_) {
                    if (_setupMode) setState(() => _setupMode = false);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _passCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: _setupMode ? 'New password (min 6 chars)' : 'Password',
                  ),
                  onSubmitted: (_) => _submit(),
                ),
                if (_setupMode) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: _confirmCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Confirm password'),
                    onSubmitted: (_) => _submit(),
                  ),
                ],
                if (_error.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(_error, style: const TextStyle(color: AppColors.badFg, fontSize: 13)),
                ],
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (_setupMode)
                      TextButton(
                        onPressed: _busy ? null : () => setState(() => _setupMode = false),
                        child: const Text('Back'),
                      ),
                    const Spacer(),
                    ElevatedButton(
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(_setupMode ? 'Set password & Sign in' : 'Sign in'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () => setState(() => _showServer = !_showServer),
                  child: Text(
                    _showServer ? 'Hide server settings' : 'Server settings (${widget.state.api.baseUrl})',
                    style: const TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                ),
                if (_showServer) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _urlCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Backend API URL',
                            hintText: 'http://10.0.2.2:4000',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () async {
                          await widget.state.setServerUrl(_urlCtrl.text);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Server URL saved: ${widget.state.api.baseUrl}')),
                            );
                          }
                        },
                        child: const Text('Save'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
