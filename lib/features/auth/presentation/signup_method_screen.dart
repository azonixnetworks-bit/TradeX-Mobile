import 'package:flutter/material.dart';

import 'widgets/auth_form_components.dart';

class SignupMethodScreen extends StatelessWidget {
  const SignupMethodScreen({
    super.key,
    required this.onBack,
    required this.onGoogle,
    required this.onEmail,
    required this.onMobile,
    required this.onSignIn,
    required this.googleBusy,
    this.errorMessage,
  });

  final VoidCallback onBack;
  final VoidCallback onGoogle;
  final VoidCallback onEmail;
  final VoidCallback onMobile;
  final VoidCallback onSignIn;
  final bool googleBusy;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) => TradeXAuthPage(
    title: 'Create Your Account',
    subtitle: 'Choose the easiest way to get started with TradeX.',
    onBack: onBack,
    securityDecor: true,
    centerContentVertically: true,
    footer: Wrap(
      alignment: WrapAlignment.center,
      children: [
        const Text('Already have an account? '),
        GestureDetector(
          onTap: onSignIn,
          child: const Text(
            'Sign In',
            style: TextStyle(
              color: Color(0xFF916100),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          key: const Key('signup_google'),
          onPressed: googleBusy ? null : onGoogle,
          icon: googleBusy
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.g_mobiledata_rounded, size: 30),
          label: const Text('Continue with Google'),
          style: _methodStyle,
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          key: const Key('signup_email'),
          onPressed: onEmail,
          icon: const Icon(Icons.mail_outline_rounded),
          label: const Text('Continue with Email'),
          style: _methodStyle,
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const Key('signup_mobile'),
          onPressed: onMobile,
          icon: const Icon(Icons.phone_android_rounded),
          label: const Text('Continue with Mobile Number'),
          style: _methodStyle,
        ),
        if (errorMessage != null) ...[
          const SizedBox(height: 14),
          Text(
            errorMessage!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFFD32F2F),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    ),
  );
}

final _methodStyle = ButtonStyle(
  minimumSize: const WidgetStatePropertyAll(Size.fromHeight(56)),
  shape: WidgetStatePropertyAll(
    RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
  ),
);
