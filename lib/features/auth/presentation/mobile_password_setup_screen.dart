import '../../../core/domain/user_facing_exception.dart';

import 'package:flutter/material.dart';

import 'widgets/auth_form_components.dart';

class MobilePasswordSetupScreen extends StatefulWidget {
  const MobilePasswordSetupScreen({
    super.key,
    required this.onBack,
    required this.onContinue,
  });

  final VoidCallback onBack;
  final Future<void> Function(String password, String confirmation) onContinue;

  @override
  State<MobilePasswordSetupScreen> createState() =>
      _MobilePasswordSetupScreenState();
}

class _MobilePasswordSetupScreenState extends State<MobilePasswordSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _hidePassword = true;
  bool _hideConfirmation = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';
    if (password.length < 8) {
      return 'Use at least 8 characters.';
    }
    if (!RegExp(r'[a-z]').hasMatch(password) ||
        !RegExp(r'[A-Z]').hasMatch(password) ||
        !RegExp(r'[0-9]').hasMatch(password) ||
        !RegExp(r'[^A-Za-z0-9]').hasMatch(password)) {
      return 'Use uppercase, lowercase, number, and symbol.';
    }
    return null;
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false) || _busy) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onContinue(_password.text, _confirmation.text);
    } catch (error) {
      if (mounted) {
        setState(() => _error = userFacingErrorMessage(error));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => TradeXAuthPage(
    title: 'Create Your Password',
    subtitle: 'Use this mobile number and password the next time you sign in.',
    onBack: widget.onBack,
    securityDecor: true,
    child: Form(
      key: _formKey,
      child: Column(
        children: [
          TradeXAuthField(
            key: const Key('mobile_signup_password'),
            controller: _password,
            label: 'Password',
            icon: Icons.lock_outline_rounded,
            obscureText: _hidePassword,
            validator: _validatePassword,
            suffixIcon: IconButton(
              onPressed: () => setState(() => _hidePassword = !_hidePassword),
              icon: Icon(
                _hidePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
          const SizedBox(height: 14),
          TradeXAuthField(
            key: const Key('mobile_signup_password_confirmation'),
            controller: _confirmation,
            label: 'Confirm Password',
            icon: Icons.lock_reset_rounded,
            obscureText: _hideConfirmation,
            validator: (value) =>
                value == _password.text ? null : 'Passwords do not match.',
            onFieldSubmitted: (_) => _submit(),
            suffixIcon: IconButton(
              onPressed: () =>
                  setState(() => _hideConfirmation = !_hideConfirmation),
              icon: Icon(
                _hideConfirmation
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            TradeXErrorBanner(message: _error!),
          ],
          const SizedBox(height: 20),
          TradeXGoldButton(
            label: 'Continue',
            onPressed: _submit,
            loading: _busy,
            icon: Icons.arrow_forward_rounded,
          ),
        ],
      ),
    ),
  );
}
