import 'dart:async';

import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/domain/api_gateway.dart';
import '../../../core/domain/user_facing_exception.dart';
import '../../../core/theme/tradex_colors.dart';
import '../../../core/theme/tradex_design_system.dart';

class ProfileCompletionScreen extends StatefulWidget {
  const ProfileCompletionScreen({super.key, required this.apiClient});
  final ApiGateway apiClient;

  @override
  State<ProfileCompletionScreen> createState() =>
      _ProfileCompletionScreenState();
}

class _ProfileCompletionScreenState extends State<ProfileCompletionScreen> {
  final _name = TextEditingController();
  final _dob = TextEditingController();
  final _address = TextEditingController();
  String _country = 'LK';
  bool _confirmName = false;
  bool _busy = false;
  late Future<Map<String, dynamic>> _state;

  @override
  void initState() {
    super.initState();
    _state = _load();
  }

  Future<Map<String, dynamic>> _load() async {
    final response = await widget.apiClient.getJson(
      '/api/v1/profile/completion',
    );
    final data = Map<String, dynamic>.from(response['data'] as Map);
    _name.text = data['full_name']?.toString() ?? '';
    _dob.text = data['date_of_birth']?.toString() ?? '';
    _address.text = data['address']?.toString() ?? '';
    _country = data['country_code']?.toString() ?? 'LK';
    return data;
  }

  @override
  void dispose() {
    _name.dispose();
    _dob.dispose();
    _address.dispose();
    super.dispose();
  }

  void _refresh() {
    setState(() {
      _state = _load();
    });
  }

  void _pickCountry() => showCountryPicker(
    context: context,
    showPhoneCode: true,
    showSearch: true,
    onSelect: (country) => setState(() => _country = country.countryCode),
  );

  Future<void> _save(Map<String, dynamic> current) async {
    if (_busy) return;
    if (current['name_locked'] != true && _name.text.trim().isEmpty) {
      _message('Enter your full legal name.');
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.apiClient.patchJson('/api/v1/profile/completion', {
        if (current['name_locked'] != true) ...{
          'full_name': _name.text.trim(),
          'confirm_full_name': _confirmName,
        },
        'country_code': _country,
        'date_of_birth': _dob.text.trim().isEmpty ? null : _dob.text.trim(),
        'address': _address.text.trim().isEmpty ? null : _address.text.trim(),
      });
      _message('Profile details saved.');
      _refresh();
    } on UserFacingException catch (error) {
      _message(error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addEmail() async {
    final verified = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _EmailVerificationDialog(apiClient: widget.apiClient),
    );
    if (verified == true) {
      _message('Email verified successfully.');
      _refresh();
    }
  }

  Future<void> _password(bool hasPassword) async {
    try {
      final response = await widget.apiClient.postJson(
        '/api/v1/profile/completion/password/request',
        const {},
      );
      final challenge = Map<String, dynamic>.from(response['data'] as Map);
      if (!mounted) return;
      final values = await showDialog<Map<String, String>>(
        context: context,
        builder: (_) => _PasswordDialog(hasCurrentPassword: hasPassword),
      );
      if (values == null) return;
      await widget.apiClient.postJson(
        '/api/v1/profile/completion/password/update',
        {
          'challenge_id': challenge['challenge_id'],
          'challenge_token': challenge['challenge_token'],
          ...values,
        },
      );
      _message(hasPassword ? 'Password changed.' : 'Password created.');
      _refresh();
    } on UserFacingException catch (error) {
      _message(error.message);
    }
  }

  Future<void> _recovery() async {
    final email = await _textDialog(
      'Email Recovery',
      'New email address',
      TextInputType.emailAddress,
    );
    if (email == null) return;
    try {
      await widget.apiClient.postJson(
        '/api/v1/profile/completion/email-recovery',
        {'email': email},
      );
      _message('Recovery request sent for support review.');
    } on UserFacingException catch (error) {
      _message(error.message);
    }
  }

  Future<String?> _textDialog(
    String title,
    String label,
    TextInputType type,
  ) async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          keyboardType: type,
          decoration: InputDecoration(labelText: label),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    controller.dispose();
    return value?.isEmpty == true ? null : value;
  }

  void _message(String value) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(value)));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Complete Your Profile')),
    body: FutureBuilder<Map<String, dynamic>>(
      future: _state,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: OutlinedButton.icon(
              onPressed: _refresh,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry Profile Setup'),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final data = snapshot.data!;
        final percent = data['completion_percent'] as int? ?? 0;
        return ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Text(
              '$percent% complete',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: TradeXTypography.black),
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: percent / 100,
              color: TradeXColors.goldBright,
              minHeight: 9,
              borderRadius: BorderRadius.circular(TradeXRadii.lg),
            ),
            const SizedBox(height: 22),
            TextField(
              controller: _name,
              readOnly: data['name_locked'] == true,
              decoration: InputDecoration(
                labelText: 'Full Name',
                helperText: data['name_locked'] == true
                    ? 'Confirmed and locked'
                    : 'Confirm carefully — this cannot be changed later',
              ),
            ),
            if (data['name_locked'] != true)
              CheckboxListTile(
                value: _confirmName,
                onChanged: (value) =>
                    setState(() => _confirmName = value == true),
                title: const Text(
                  'I confirm this is my correct full legal name',
                ),
                contentPadding: EdgeInsets.zero,
              ),
            const SizedBox(height: 12),
            InkWell(
              onTap: data['country_change_available'] == true
                  ? _pickCountry
                  : null,
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Country',
                  helperText: data['country_change_available'] == true
                      ? 'Country can be changed once before financial setup'
                      : 'Country change is locked',
                  suffixIcon: const Icon(Icons.public_rounded),
                ),
                child: Text(_country),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _dob,
              readOnly: true,
              decoration: const InputDecoration(
                labelText: 'Date of Birth (Optional)',
                hintText: 'YYYY-MM-DD',
              ),
              onTap: () async {
                final date = await showDatePicker(
                  context: context,
                  firstDate: DateTime(1900),
                  lastDate: DateTime.now(),
                  initialDate: DateTime(2000),
                );
                if (date != null) {
                  _dob.text = date.toIso8601String().substring(0, 10);
                }
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _address,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Address (Optional)',
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : () => _save(data),
              child: Text(_busy ? 'Saving…' : 'Save Profile'),
            ),
            const Divider(height: 36),
            ListTile(
              leading: const Icon(Icons.email_outlined),
              title: Text(
                data['email_verified'] == true
                    ? data['email']?.toString() ?? 'Verified email'
                    : 'Add and verify email',
              ),
              subtitle: Text(
                data['email_verified'] == true
                    ? 'Verified'
                    : 'Required for password and secure recovery',
              ),
              trailing: data['email_verified'] == true
                  ? const Icon(Icons.verified, color: Colors.green)
                  : const Icon(Icons.chevron_right),
              onTap: data['email_verified'] == true ? null : _addEmail,
            ),
            ListTile(
              leading: const Icon(Icons.password_rounded),
              title: Text(
                data['has_password'] == true
                    ? 'Change password'
                    : 'Create password',
              ),
              subtitle: const Text('Email OTP verification required'),
              trailing: const Icon(Icons.chevron_right),
              onTap: data['email_verified'] == true
                  ? () => _password(data['has_password'] == true)
                  : null,
            ),
            if (data['email_verified'] == true &&
                data['email_recovery_available'] == true)
              ListTile(
                leading: const Icon(Icons.support_agent_rounded),
                title: const Text('Email unavailable?'),
                subtitle: const Text('Request audited support recovery'),
                trailing: const Icon(Icons.chevron_right),
                onTap: _recovery,
              ),
          ],
        );
      },
    ),
  );
}

class _EmailVerificationDialog extends StatefulWidget {
  const _EmailVerificationDialog({required this.apiClient});

  final ApiGateway apiClient;

  @override
  State<_EmailVerificationDialog> createState() =>
      _EmailVerificationDialogState();
}

class _EmailVerificationDialogState extends State<_EmailVerificationDialog> {
  final email = TextEditingController();
  final otp = TextEditingController();
  String? challengeId;
  String? challengeToken;
  String? error;
  bool busy = false;

  bool get otpSent => challengeId != null && challengeToken != null;

  @override
  void dispose() {
    email.dispose();
    otp.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    final value = email.text.trim().toLowerCase();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)) {
      setState(() => error = 'Enter a valid email address.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final response = await widget.apiClient.postJson(
        '/api/v1/profile/completion/email/request',
        {'email': value},
      );
      final data = Map<String, dynamic>.from(response['data'] as Map);
      if (!mounted) return;
      setState(() {
        challengeId = data['challenge_id']?.toString();
        challengeToken = data['challenge_token']?.toString();
        otp.clear();
      });
    } on UserFacingException catch (failure) {
      if (mounted) setState(() => error = failure.message);
    } catch (_) {
      if (mounted) setState(() => error = 'Could not send the email OTP.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _verify() async {
    if (!RegExp(r'^\d{6}$').hasMatch(otp.text.trim())) {
      setState(() => error = 'Enter the 6-digit verification code.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.apiClient.postJson(
        '/api/v1/profile/completion/email/confirm',
        {
          'challenge_id': challengeId,
          'challenge_token': challengeToken,
          'otp_code': otp.text.trim(),
        },
      );
      if (mounted) Navigator.pop(context, true);
    } on UserFacingException catch (failure) {
      if (mounted) setState(() => error = failure.message);
    } catch (_) {
      if (mounted) setState(() => error = 'Could not verify the email OTP.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _pasteOtp() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final digits = (data?.text ?? '').replaceAll(RegExp(r'\D'), '');
    otp.text = digits.length > 6 ? digits.substring(0, 6) : digits;
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Add & Verify Email'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const ValueKey('profile-email-input'),
            controller: email,
            enabled: !busy && !otpSent,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.send,
            onSubmitted: (_) {
              if (!otpSent) unawaited(_sendOtp());
            },
            decoration: const InputDecoration(labelText: 'Email address'),
          ),
          const SizedBox(height: 12),
          if (!otpSent)
            FilledButton(
              key: const ValueKey('send-profile-email-otp'),
              onPressed: busy ? null : _sendOtp,
              child: Text(busy ? 'Sending…' : 'Send OTP'),
            ),
          if (otpSent) ...[
            Text(
              'Verification code sent to ${email.text.trim()}.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            TextField(
              key: const ValueKey('profile-email-otp-input'),
              controller: otp,
              autofocus: true,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => unawaited(_verify()),
              decoration: const InputDecoration(labelText: '6-digit OTP'),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: busy ? null : _pasteOtp,
                icon: const Icon(Icons.content_paste, size: 18),
                label: const Text('Paste OTP'),
              ),
            ),
            FilledButton(
              key: const ValueKey('verify-profile-email-otp'),
              onPressed: busy ? null : _verify,
              child: Text(busy ? 'Verifying…' : 'Verify'),
            ),
          ],
          if (error != null) ...[
            const SizedBox(height: 10),
            Text(error!, style: const TextStyle(color: Colors.redAccent)),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
    ],
  );
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({required this.hasCurrentPassword});
  final bool hasCurrentPassword;
  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final current = TextEditingController();
  final password = TextEditingController();
  final confirmation = TextEditingController();
  final otp = TextEditingController();

  InputDecoration _field(String label, IconData icon) => InputDecoration(
    labelText: label,
    prefixIcon: Icon(icon, color: context.palette.goldText),
    filled: true,
    fillColor: context.palette.surfaceMuted,
  );

  @override
  void dispose() {
    current.dispose();
    password.dispose();
    confirmation.dispose();
    otp.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: context.palette.surfaceRaised,
    insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(TradeXRadii.xl),
      side: BorderSide(color: context.palette.border),
    ),
    title: Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: context.palette.goldSoft,
            borderRadius: BorderRadius.circular(TradeXRadii.sm),
          ),
          child: Icon(
            Icons.lock_outline_rounded,
            color: context.palette.goldText,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            widget.hasCurrentPassword ? 'Change Password' : 'Create Password',
            style: TextStyle(
              color: context.palette.primaryText,
              fontSize: 21 * TradeXTypography.scale,
              fontWeight: TradeXTypography.extraBold,
            ),
          ),
        ),
      ],
    ),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.hasCurrentPassword) ...[
            TextField(
              controller: current,
              obscureText: true,
              decoration: _field(
                'Current password',
                Icons.lock_outline_rounded,
              ),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: password,
            obscureText: true,
            decoration: _field('New password', Icons.key_outlined),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: confirmation,
            obscureText: true,
            decoration: _field(
              'Confirm password',
              Icons.check_circle_outline_rounded,
            ),
          ),
          const SizedBox(height: 12),
          Divider(color: context.palette.border),
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 10),
            child: Text(
              'Enter the 6-digit code sent to your email.',
              style: TextStyle(
                color: context.palette.secondaryText,
                fontSize: 13 * TradeXTypography.scale,
              ),
            ),
          ),
          TextField(
            controller: otp,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            decoration: _field('Email OTP', Icons.mail_outline_rounded),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () async {
                final data = await Clipboard.getData(Clipboard.kTextPlain);
                if (!mounted) return;
                final digits = (data?.text ?? '').replaceAll(RegExp(r'\D'), '');
                otp.text = digits.length > 6 ? digits.substring(0, 6) : digits;
              },
              icon: const Icon(Icons.content_paste, size: 18),
              label: const Text('Paste OTP'),
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, {
          'current_password': current.text,
          'password': password.text,
          'password_confirmation': confirmation.text,
          'otp_code': otp.text,
        }),
        child: const Text('Save'),
      ),
    ],
  );
}
