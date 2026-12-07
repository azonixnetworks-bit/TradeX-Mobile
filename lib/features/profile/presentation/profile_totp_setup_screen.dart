import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/domain/api_gateway.dart';
import '../../../core/domain/user_facing_exception.dart';

import 'package:tradex_mobile/core/theme/tradex_design_system.dart';

class ProfileTotpSetupScreen extends StatefulWidget {
  const ProfileTotpSetupScreen({super.key, required this.apiClient});
  final ApiGateway apiClient;

  @override
  State<ProfileTotpSetupScreen> createState() => _ProfileTotpSetupScreenState();
}

class _ProfileTotpSetupScreenState extends State<ProfileTotpSetupScreen> {
  final _code = TextEditingController();
  late Future<Map<String, dynamic>> _setup;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _setup = widget.apiClient.postJson('/api/v1/profile/totp/setup', const {});
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final code = _code.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code) || _busy) return;
    setState(() => _busy = true);
    try {
      await widget.apiClient.postJson('/api/v1/profile/totp/confirm', {
        'totp_code': code,
      });
      if (mounted) Navigator.of(context).pop(true);
    } on UserFacingException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Set Up Authenticator')),
    body: FutureBuilder<Map<String, dynamic>>(
      future: _setup,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final data = Map<String, dynamic>.from(snapshot.data!['data'] as Map);
        final secret = data['secret'].toString();
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Scan this QR code with Google Authenticator, Microsoft Authenticator, Authy, or another authenticator app.',
            ),
            const SizedBox(height: 20),
            Center(
              child: Container(
                color: Colors.white,
                padding: const EdgeInsets.all(12),
                child: QrImageView(
                  data: data['otpauth_uri'].toString(),
                  size: 210,
                ),
              ),
            ),
            const SizedBox(height: 18),
            SelectableText(
              secret,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: TradeXTypography.bold,
                letterSpacing: 1.5,
              ),
            ),
            TextButton.icon(
              onPressed: () => Clipboard.setData(ClipboardData(text: secret)),
              icon: const Icon(Icons.copy),
              label: const Text('Copy setup key'),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _code,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              decoration: const InputDecoration(
                labelText: '6-digit authenticator code',
              ),
              onSubmitted: (_) => _confirm(),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _confirm,
              child: Text(_busy ? 'Verifying…' : 'Verify and Enable'),
            ),
          ],
        );
      },
    ),
  );
}
