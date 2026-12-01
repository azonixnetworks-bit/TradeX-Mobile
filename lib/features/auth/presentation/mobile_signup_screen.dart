import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/domain/user_facing_exception.dart';
import 'widgets/auth_form_components.dart';

class MobileSignupSelection {
  const MobileSignupSelection({
    required this.countryCode,
    required this.countryName,
    required this.dialCode,
    required this.phone,
  });

  final String countryCode;
  final String countryName;
  final String dialCode;
  final String phone;
}

class MobileSignupScreen extends StatefulWidget {
  const MobileSignupScreen({
    super.key,
    required this.onBack,
    required this.onContinue,
  });

  final VoidCallback onBack;
  final Future<void> Function(MobileSignupSelection) onContinue;

  @override
  State<MobileSignupScreen> createState() => _MobileSignupScreenState();
}

class _MobileSignupScreenState extends State<MobileSignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _country = TextEditingController(text: 'Sri Lanka');
  final _phone = TextEditingController();
  String _countryCode = 'LK';
  String _dialCode = '94';
  bool _submitting = false;
  String? _requestError;

  @override
  void dispose() {
    _country.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _selectCountry() => showCountryPicker(
    context: context,
    showPhoneCode: true,
    showSearch: true,
    favorite: const ['LK', 'IN', 'AE', 'GB', 'US'],
    countryListTheme: CountryListThemeData(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      inputDecoration: InputDecoration(
        hintText: 'Search country or dialing code',
        prefixIcon: const Icon(Icons.search),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    onSelect: (country) => setState(() {
      _countryCode = country.countryCode;
      _dialCode = country.phoneCode;
      _country.text = country.name;
      _phone.clear();
    }),
  );

  String get _nationalNumber {
    final digits = _phone.text.replaceAll(RegExp(r'\D'), '');
    return const {'LK', 'GB', 'IN', 'AE'}.contains(_countryCode)
        ? digits.replaceFirst(RegExp(r'^0'), '')
        : digits;
  }

  Future<void> _continue() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_submitting) return;

    setState(() {
      _submitting = true;
      _requestError = null;
    });

    try {
      await widget.onContinue(
        MobileSignupSelection(
          countryCode: _countryCode,
          countryName: _country.text,
          dialCode: _dialCode,
          phone: '+$_dialCode$_nationalNumber',
        ),
      );
    } on UserFacingException catch (error) {
      if (mounted) setState(() => _requestError = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _requestError =
              'SMS verification could not be started. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) => TradeXAuthPage(
    title: 'Create Account with Mobile Number',
    subtitle: 'Select your country and enter the mobile number for your new TradeX account.',
    onBack: widget.onBack,
    securityDecor: true,
    centerContentVertically: true,
    child: Form(
      key: _formKey,
      child: Column(
        children: [
          TradeXAuthField(
            key: const Key('signup_country'),
            controller: _country,
            label: 'Country',
            icon: Icons.public_rounded,
            readOnly: true,
            onTap: _selectCountry,
          ),
          const SizedBox(height: 13),
          TradeXAuthField(
            key: const Key('signup_mobile_number'),
            controller: _phone,
            label: 'Mobile Number',
            icon: Icons.phone_android_rounded,
            prefixText: '+$_dialCode ',
            keyboardType: TextInputType.phone,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(15),
            ],
            onChanged: (_) {
              if (_requestError != null) {
                setState(() => _requestError = null);
              }
            },
            validator: (_) {
              if (_nationalNumber.isEmpty) {
                return 'Mobile number is required.';
              }
              final full = '$_dialCode$_nationalNumber';
              if (_nationalNumber.length < 6 || full.length > 15) {
                return 'Enter a valid mobile number.';
              }
              return null;
            },
          ),
          const SizedBox(height: 10),
          if (_requestError != null) ...[
            TradeXErrorBanner(message: _requestError!),
            const SizedBox(height: 10),
          ],
          const Text(
            'We will send a 6-digit SMS verification code to this number.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF667085), fontSize: 12),
          ),
          const SizedBox(height: 18),
          TradeXGoldButton(
            label: 'Continue',
            onPressed: _continue,
            loading: _submitting,
          ),
        ],
      ),
    ),
  );
}
