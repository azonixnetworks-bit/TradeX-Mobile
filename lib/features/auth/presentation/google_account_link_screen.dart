import '../../../core/domain/user_facing_exception.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/domain/api_gateway.dart';
import '../../../core/theme/tradex_design_system.dart';
import '../domain/services/google_identity_service.dart';

class GoogleAccountLinkScreen extends StatefulWidget {
  const GoogleAccountLinkScreen({
    super.key,
    required this.apiClient,
    required this.googleIdentityService,
  });

  final ApiGateway apiClient;
  final GoogleIdentityService googleIdentityService;

  @override
  State<GoogleAccountLinkScreen> createState() =>
      _GoogleAccountLinkScreenState();
}

class _GoogleAccountLinkScreenState extends State<GoogleAccountLinkScreen> {
  final _totpController = TextEditingController();
  bool _submitting = false;
  bool _linked = false;
  String? _message;

  @override
  void dispose() {
    _totpController.dispose();
    super.dispose();
  }

  Future<void> _link() async {
    final code = _totpController.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(
        () => _message = 'Enter your current 6-digit authenticator code.',
      );
      return;
    }
    setState(() {
      _submitting = true;
      _message = null;
    });
    try {
      final credential = await widget.googleIdentityService.authenticate();
      await widget.apiClient.postJson('/api/v1/auth/social/google/link', {
        'credential': credential.idToken,
        'totp_code': code,
      });
      if (!mounted) return;
      setState(() {
        _linked = true;
        _message = '${credential.email} is now linked securely.';
        _totpController.clear();
      });
    } catch (error) {
      await widget.googleIdentityService.signOut();
      if (mounted) setState(() => _message = userFacingErrorMessage(error));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      appBar: AppBar(title: const Text('Google Sign-In')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    _linked ? Icons.verified_rounded : Icons.security_rounded,
                    size: 42,
                    color: _linked ? palette.success : palette.goldText,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _linked
                        ? 'Google account linked'
                        : 'Link your Google account',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'After linking, you can use Google plus your TradeX authenticator code to sign in. TradeX never receives your Google password.',
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: palette.secondaryText),
                  ),
                  const SizedBox(height: 22),
                  TextField(
                    controller: _totpController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    maxLength: 6,
                    decoration: const InputDecoration(
                      labelText: 'Authenticator code',
                      prefixIcon: Icon(Icons.shield_outlined),
                      counterText: '',
                    ),
                  ),
                  if (_message != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _message!,
                      style: TextStyle(
                        color: _linked ? palette.success : palette.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _submitting ? null : _link,
                      icon: _submitting
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.link_rounded),
                      label: Text(
                        _linked
                            ? 'Link another Google account'
                            : 'Link Google account',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
