import 'package:flutter/material.dart';

import 'widgets/auth_form_components.dart';

import 'package:tradex_mobile/core/theme/tradex_colors.dart';
import 'package:tradex_mobile/core/theme/tradex_design_system.dart';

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
              color: TradeXColorTones.amber720,
              fontWeight: TradeXTypography.bold,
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
          label: const Text('Sign Up with Google'),
          style: context.authenticationMethod(primary: context.isDarkMode),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          key: const Key('signup_email'),
          onPressed: onEmail,
          icon: const Icon(Icons.mail_outline_rounded),
          label: const Text('Sign Up with Email'),
          style: context.authenticationMethod(primary: context.isDarkMode),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const Key('signup_mobile'),
          onPressed: onMobile,
          icon: const Icon(Icons.phone_android_rounded),
          label: const Text('Sign Up with Mobile Number'),
          style: context.authenticationMethod(primary: context.isDarkMode),
        ),
        if (errorMessage != null) ...[
          const SizedBox(height: 14),
          Text(
            errorMessage!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: TradeXColorTones.red490,
              fontWeight: TradeXTypography.semibold,
            ),
          ),
        ],
      ],
    ),
  );
}
