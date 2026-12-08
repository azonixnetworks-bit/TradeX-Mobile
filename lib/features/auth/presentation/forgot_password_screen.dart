import '../../../core/domain/user_facing_exception.dart';

import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'widgets/auth_form_components.dart';

import 'package:tradex_mobile/core/theme/tradex_colors.dart';
import 'package:tradex_mobile/core/theme/tradex_design_system.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({
    super.key,
    required this.onBack,
    required this.onSubmit,
  });

  final VoidCallback onBack;

  final Future<void> Function({
    required String email,
    required String whatsappNumber,
  })
  onSubmit;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _emailController = TextEditingController();

  final TextEditingController _whatsappController = TextEditingController();

  final TextEditingController _countryController = TextEditingController(
    text: 'Sri Lanka',
  );

  String _countryCode = 'LK';
  String _dialCode = '94';

  bool _submitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _whatsappController.dispose();
    _countryController.dispose();
    super.dispose();
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';

    if (email.isEmpty) {
      return null;
    }

    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Enter a valid email address.';
    }

    return null;
  }

  String? _validateWhatsApp(String? value) {
    final number = _nationalNumber;

    if (number.isEmpty) {
      return _emailController.text.trim().isEmpty
          ? 'Enter your email or mobile number.'
          : null;
    }

    if (number.length < 6 || '$_dialCode$number'.length > 15) {
      return 'Enter a valid mobile number.';
    }

    return null;
  }

  String get _nationalNumber {
    final digits = _whatsappController.text.replaceAll(RegExp(r'\D'), '');
    return const {'LK', 'GB', 'IN', 'AE'}.contains(_countryCode)
        ? digits.replaceFirst(RegExp(r'^0'), '')
        : digits;
  }

  String get _fullMobileNumber =>
      _nationalNumber.isEmpty ? '' : '+$_dialCode$_nationalNumber';

  void _selectCountry() => showCountryPicker(
    context: context,
    showPhoneCode: true,
    showSearch: true,
    favorite: const ['LK', 'IN', 'AE', 'GB', 'US'],
    onSelect: (country) => setState(() {
      _countryCode = country.countryCode;
      _dialCode = country.phoneCode;
      _countryController.text = country.name;
      _whatsappController.clear();
      _errorMessage = null;
    }),
  );

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      await widget.onSubmit(
        email: _emailController.text.trim(),
        whatsappNumber: _fullMobileNumber,
      );
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _errorMessage = userFacingErrorMessage(error);
      });
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return TradeXAuthPage(
      title: 'Forgot Password',

      subtitle: 'Enter your registered email or mobile number. Both contacts must be verified to reset your password.',

      onBack: widget.onBack,

      decorTopAsset:
          'assets/auth_recovery_ui/subtle_gold_uptrend_candlesticks.png',

      decorFooterAsset: 'assets/auth_recovery_ui/soft_ivory_wave_layers.png',

      child: Form(
        key: _formKey,
        child: Column(
          children: [
            // EMAIL HEADER — GOLD
            const _RecoverySectionLabel(
              icon: Icons.mail_outline_rounded,
              iconColor: TradeXColorTones.amber540Variant1,
              label: 'Recover with your email',
            ),

            const SizedBox(height: 10),

            TradeXAuthField(
              key: const Key('recovery_email'),
              controller: _emailController,
              label: 'Email Address',
              icon: Icons.mail_outline_rounded,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              validator: _validateEmail,
            ),

            const SizedBox(height: 16),

            const _OrDivider(),

            const SizedBox(height: 16),

            // WHATSAPP HEADER — ORIGINAL PNG + GREEN
            const _RecoverySectionLabel(
              asset: 'assets/auth_recovery_ui/minimal_chat_phone_icon.png',
              iconColor: TradeXColorTones.green510,
              label: 'Recover with your mobile number',
            ),

            const SizedBox(height: 10),

            TradeXAuthField(
              key: const Key('recovery_country'),
              controller: _countryController,
              label: 'Country',
              icon: Icons.public_rounded,
              readOnly: true,
              onTap: _selectCountry,
            ),

            const SizedBox(height: 12),

            TradeXAuthField(
              key: const Key('recovery_mobile_number'),
              controller: _whatsappController,
              label: 'Mobile Number',
              icon: Icons.phone_android_rounded,
              prefixText: '+$_dialCode ',
              hintText: _countryCode == 'LK' ? '77 123 4567' : 'Mobile number',
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(15),
              ],
              validator: _validateWhatsApp,
              onFieldSubmitted: (_) {
                if (!_submitting) {
                  _submit();
                }
              },
            ),

            const SizedBox(height: 14),

            const TradeXInfoBanner(
              message: 'For privacy, TradeX returns the same response whether or not the account details are eligible.',
              icon: Icons.info_outline_rounded,
            ),

            if (_errorMessage != null) ...[
              const SizedBox(height: 14),
              TradeXErrorBanner(message: _errorMessage!),
            ],

            const SizedBox(height: 18),

            TradeXGoldButton(
              label: 'Send Code',
              onPressed: _submit,
              loading: _submitting,
              icon: Icons.lock_reset_rounded,
            ),
          ],
        ),
      ),
    );
  }
}

// EMAIL AND WHATSAPP HEADER ICON COMPONENT
class _RecoverySectionLabel extends StatelessWidget {
  const _RecoverySectionLabel({
    this.icon,
    this.asset,
    required this.iconColor,
    required this.label,
  });

  final IconData? icon;
  final String? asset;
  final Color iconColor;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (asset != null)
          Image.asset(
            asset!,
            width: 25,
            height: 25,
            fit: BoxFit.contain,
            color: iconColor,
            colorBlendMode: BlendMode.srcIn,
          )
        else
          Icon(icon ?? Icons.help_outline_rounded, size: 25, color: iconColor),

        const SizedBox(width: 10),

        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: TradeXTypography.extraBold),
          ),
        ),
      ],
    );
  }
}

// OR DIVIDER — UNCHANGED
class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider()),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'OR',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontWeight: TradeXTypography.extraBold,
              letterSpacing: 1.4,
            ),
          ),
        ),

        const Expanded(child: Divider()),
      ],
    );
  }
}
