import 'dart:async';

import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/domain/user_facing_exception.dart';
import '../../../core/theme/tradex_design_system.dart';
import '../domain/repositories/auth_repositories.dart';
import '../domain/services/google_identity_service.dart';
import '../domain/services/quick_unlock_service.dart';
import 'quick_unlock_screen.dart';

import 'package:tradex_mobile/core/theme/tradex_colors.dart';

enum _LoginStage { method, credentials, totp, quickSetup }

enum _LoginKind { email, google, mobile }

class StagedLoginScreen extends StatefulWidget {
  const StagedLoginScreen({
    super.key,
    required this.onBack,
    required this.onForgotPassword,
    required this.onCreateAccount,
    required this.onLogin,
    required this.onAuthenticated,
    required this.onConfigureQuickUnlock,
    this.onGoogleLogin,
    required this.onPhoneLogin,
    this.googleIdentityService,
    this.quickUnlockConfig,
    this.onQuickUnlock,
    required this.quickUnlockService,
    this.initialMobileLogin,
  });

  final VoidCallback onBack;
  final VoidCallback onForgotPassword;
  final VoidCallback onCreateAccount;
  final VoidCallback onAuthenticated;
  final QuickUnlockConfig? quickUnlockConfig;
  final Future<void> Function()? onQuickUnlock;
  final QuickUnlockService quickUnlockService;
  final SavedMobileLogin? initialMobileLogin;
  final GoogleIdentityService? googleIdentityService;
  final Future<void> Function({
    required String email,
    required String password,
    String? totpCode,
    String? recoveryCode,
    String? quickUnlockMethod,
    String? quickUnlockPin,
  })
  onLogin;
  final Future<void> Function({
    required String idToken,
    required String totpCode,
  })?
  onGoogleLogin;
  final Future<bool> Function({required String phone, required String password})
  onPhoneLogin;
  final Future<void> Function({
    required bool biometricEnabled,
    required bool passcodeEnabled,
    required String totpCode,
    String? pin,
  })
  onConfigureQuickUnlock;

  @override
  State<StagedLoginScreen> createState() => _StagedLoginScreenState();
}

class _StagedLoginScreenState extends State<StagedLoginScreen> {
  final _credentialsKey = GlobalKey<FormState>();
  final _totpKey = GlobalKey<FormState>();
  final _setupKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _country = TextEditingController(text: 'Sri Lanka');
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _totp = TextEditingController();
  final _setupTotp = TextEditingController();
  final _pin = TextEditingController();
  final _pinConfirmation = TextEditingController();

  _LoginStage _stage = _LoginStage.method;
  _LoginKind _kind = _LoginKind.email;
  GoogleSocialCredential? _googleCredential;
  bool _busy = false;
  bool _obscurePassword = true;
  bool _useRecoveryCode = false;
  bool _enableFingerprint = false;
  bool _enablePin = false;
  bool _showRememberedUnlock = true;
  String? _error;
  String _countryCode = 'LK';
  String _dialCode = '94';
  String? _storedInternationalPhone;
  bool _showingMaskedPhone = false;

  String get _nationalPhoneNumber {
    if (_showingMaskedPhone && _storedInternationalPhone != null) {
      final digits = _storedInternationalPhone!.replaceAll(RegExp(r'\D'), '');
      return digits.startsWith(_dialCode)
          ? digits.substring(_dialCode.length)
          : digits;
    }
    final digits = _phone.text.replaceAll(RegExp(r'\D'), '');
    return const {'LK', 'GB', 'IN', 'AE'}.contains(_countryCode)
        ? digits.replaceFirst(RegExp(r'^0'), '')
        : digits;
  }

  String get _internationalPhoneNumber => '+$_dialCode$_nationalPhoneNumber';

  bool get _rememberedUnlockAvailable {
    final config = widget.quickUnlockConfig;
    return widget.onQuickUnlock != null &&
        config != null &&
        (config.hasBiometric || config.hasPasscode);
  }

  @override
  void initState() {
    super.initState();
    unawaited(
      SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: const [SystemUiOverlay.bottom],
      ),
    );
    if (_rememberedUnlockAvailable) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _stage == _LoginStage.method) {
          unawaited(_quickUnlock());
        }
      });
    }
    final saved = widget.initialMobileLogin;
    if (saved != null) {
      _countryCode = saved.countryCode;
      _dialCode = saved.dialCode;
      _country.text = saved.countryName;
      _storedInternationalPhone = saved.phone;
      _phone.text = _maskedNationalPhone(saved.phone, saved.dialCode);
      _showingMaskedPhone = true;
    }
  }

  String _maskedNationalPhone(String phone, String dialCode) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    final national = digits.startsWith(dialCode)
        ? digits.substring(dialCode.length)
        : digits;
    if (national.length <= 4) return national;
    final visibleStart = national.substring(0, 2);
    final visibleEnd = national.substring(national.length - 2);
    return '$visibleStart***$visibleEnd';
  }

  void _editSavedPhone() {
    if (!_showingMaskedPhone || _storedInternationalPhone == null) return;
    final digits = _storedInternationalPhone!.replaceAll(RegExp(r'\D'), '');
    _phone.text = digits.startsWith(_dialCode)
        ? digits.substring(_dialCode.length)
        : digits;
    _phone.selection = TextSelection.collapsed(offset: _phone.text.length);
    setState(() => _showingMaskedPhone = false);
  }

  @override
  void dispose() {
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    for (final controller in [
      _email,
      _country,
      _phone,
      _password,
      _totp,
      _setupTotp,
      _pin,
      _pinConfirmation,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _setStage(_LoginStage stage) => setState(() {
    _stage = stage;
    _error = null;
  });

  Future<void> _quickUnlock() async {
    if (_busy || widget.onQuickUnlock == null) return;
    setState(() => _busy = true);
    try {
      final config = widget.quickUnlockConfig;
      if (config == null || (!config.hasPasscode && !config.hasBiometric)) {
        return;
      }
      if (config.hasPasscode) {
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (routeContext) => QuickUnlockScreen(
            config: config,
            quickUnlockService: widget.quickUnlockService,
            showAsDialog: true,
            onUnlocked: () async {
              await widget.onQuickUnlock!();
              if (routeContext.mounted) Navigator.of(routeContext).pop();
            },
            onSignOut: () async => Navigator.of(routeContext).pop(),
          ),
        );
        return;
      }
      if (config.hasBiometric) {
        final ok = await widget.quickUnlockService.authenticate(
          'Confirm your fingerprint to unlock TradeX.',
        );
        if (!ok) return;
      }
      await widget.onQuickUnlock!();
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _startGoogle() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final service = widget.googleIdentityService;
      if (service == null || widget.onGoogleLogin == null) {
        throw StateError('Google sign-in is unavailable in this build.');
      }
      _googleCredential = await service.authenticate();
      _kind = _LoginKind.google;
      _totp.clear();
      _setStage(_LoginStage.totp);
    } on GoogleSignInCancelled {
      // Closing the account chooser is an intentional navigation action.
      // Keep the method screen clean and ready for another choice.
    } catch (error) {
      await widget.googleIdentityService?.signOut();
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _continueEmail() {
    if (!(_credentialsKey.currentState?.validate() ?? false)) return;
    _kind = _LoginKind.email;
    _totp.clear();
    _setStage(_LoginStage.totp);
  }

  Future<void> _loginWithMobile() async {
    if (!(_credentialsKey.currentState?.validate() ?? false) || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final authenticated = await widget.onPhoneLogin(
        phone: _internationalPhoneNumber,
        password: _password.text,
      );
      if (authenticated) widget.onAuthenticated();
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _selectCountry() => showCountryPicker(
    context: context,
    showPhoneCode: true,
    showSearch: true,
    favorite: const ['LK', 'IN', 'AE', 'GB', 'US'],
    countryListTheme: CountryListThemeData(
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(22 * TradeXRadii.scale),
      ),
      inputDecoration: InputDecoration(
        hintText: 'Search country or dialing code',
        prefixIcon: const Icon(Icons.search),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(TradeXRadii.sm),
        ),
      ),
    ),
    onSelect: (country) => setState(() {
      _countryCode = country.countryCode;
      _dialCode = country.phoneCode;
      _country.text = country.name;
      _phone.clear();
      _storedInternationalPhone = null;
      _showingMaskedPhone = false;
      _error = null;
    }),
  );

  Future<void> _verifyTotp() async {
    if (!(_totpKey.currentState?.validate() ?? false) || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final code = _totp.text.trim();
      if (_kind == _LoginKind.google) {
        await widget.onGoogleLogin!(
          idToken: _googleCredential!.idToken,
          totpCode: code,
        );
      } else {
        await widget.onLogin(
          email: _email.text.trim(),
          password: _password.text,
          totpCode: _useRecoveryCode ? null : code,
          recoveryCode: _useRecoveryCode ? code : null,
        );
      }
      if (mounted) _setStage(_LoginStage.quickSetup);
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveQuickSetup() async {
    if (!_enableFingerprint && !_enablePin) {
      widget.onAuthenticated();
      return;
    }
    if (!(_setupKey.currentState?.validate() ?? false) || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_enableFingerprint) {
        final confirmed = await widget.quickUnlockService.authenticate(
          'Confirm your fingerprint to enable TradeX Quick Unlock.',
        );
        if (!confirmed) {
          throw StateError('Fingerprint verification was cancelled.');
        }
      }
      await widget.onConfigureQuickUnlock(
        biometricEnabled: _enableFingerprint,
        passcodeEnabled: _enablePin,
        totpCode: _setupTotp.text.trim(),
        pin: _enablePin ? _pin.text : null,
      );
      widget.onAuthenticated();
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _message(Object error) {
    if (error is UserFacingException) return error.message;
    return error
        .toString()
        .replaceFirst(RegExp(r'^(Exception|StateError):\s*'), '')
        .replaceFirst(RegExp(r'^Bad state:\s*'), '');
  }

  void _back() {
    if (_busy) return;
    switch (_stage) {
      case _LoginStage.method:
        widget.onBack();
      case _LoginStage.credentials:
        _setStage(_LoginStage.method);
      case _LoginStage.totp:
        if (_kind == _LoginKind.google) {
          unawaited(widget.googleIdentityService?.signOut());
          _setStage(_LoginStage.method);
        } else {
          _setStage(_LoginStage.credentials);
        }
      case _LoginStage.quickSetup:
        widget.onAuthenticated();
    }
  }

  @override
  Widget build(BuildContext context) {
    final darkWelcome = context.isDarkMode && _stage == _LoginStage.method;
    final palette = context.palette;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _back();
      },
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: context.palette.background,
        body: Stack(
          children: [
            Positioned.fill(child: _AuthBackground(dark: darkWelcome)),
            SafeArea(
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      key: const Key('login_back_button'),
                      onPressed: _back,
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 440),
                          child: Column(
                            children: [
                              const _BrandHeader(),
                              SizedBox(
                                height: _stage == _LoginStage.method ? 18 : 28,
                              ),
                              if (_stage == _LoginStage.method) ...[
                                Text(
                                  'Welcome back',
                                  textAlign: TextAlign.center,
                                  style: darkWelcome
                                      ? _heroTitleStyle.copyWith(
                                          color: palette.primaryText,
                                        )
                                      : _heroTitleStyle,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Choose how you want to continue.',
                                  textAlign: TextAlign.center,
                                  style: darkWelcome
                                      ? _heroSubtitleStyle.copyWith(
                                          color: palette.secondaryText,
                                        )
                                      : _heroSubtitleStyle,
                                ),
                                const SizedBox(height: 24),
                              ],
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 220),
                                child: Card(
                                  key: ValueKey(_stage),
                                  color: darkWelcome
                                      ? palette.surface
                                      : TradeXLightColors.surface,
                                  elevation: 7,
                                  shadowColor: TradeXColorTones.blue840
                                      .withValues(alpha: .12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      28 * TradeXRadii.scale,
                                    ),
                                    side: BorderSide(
                                      color: darkWelcome
                                          ? palette.border
                                          : TradeXColorTones.slate80,
                                    ),
                                  ),
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 24,
                                      vertical: _stage == _LoginStage.method
                                          ? 28
                                          : 24,
                                    ),
                                    child: _stageBody(),
                                  ),
                                ),
                              ),
                              if (_stage == _LoginStage.method) ...[
                                const SizedBox(height: 20),
                                TextButton(
                                  onPressed: widget.onCreateAccount,
                                  child: const Text(
                                    'New to TradeX? Create account',
                                  ),
                                ),
                              ],
                              const SizedBox(height: 18),
                              Text(
                                'SECURE • PRIVATE • PROTECTED',
                                style: TextStyle(
                                  color: darkWelcome
                                      ? palette.goldText
                                      : TradeXColorTones.amber630Variant4,
                                  fontSize: 10 * TradeXTypography.scale,
                                  fontWeight: TradeXTypography.bold,
                                  letterSpacing: 2.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stageBody() => switch (_stage) {
    _LoginStage.method => _methodCard(),
    _LoginStage.credentials => _credentialsCard(),
    _LoginStage.totp => _totpCard(),
    _LoginStage.quickSetup => _quickSetupCard(),
  };

  Widget _methodCard() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      OutlinedButton.icon(
        key: const Key('continue_google'),
        onPressed: _busy ? null : _startGoogle,
        icon: const Icon(Icons.g_mobiledata_rounded, size: 30),
        label: const Text('Continue with Google'),
        style: context.authenticationMethod(primary: context.isDarkMode),
      ),
      const SizedBox(height: 12),
      FilledButton.icon(
        key: const Key('continue_email'),
        onPressed: _busy
            ? null
            : () {
                _kind = _LoginKind.email;
                _password.clear();
                _setStage(_LoginStage.credentials);
              },
        icon: const Icon(Icons.mail_outline_rounded),
        label: const Text('Continue with Email'),
        style: context.authenticationMethod(primary: true),
      ),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        key: const Key('continue_mobile'),
        onPressed: _busy
            ? null
            : () {
                _kind = _LoginKind.mobile;
                _password.clear();
                _setStage(_LoginStage.credentials);
              },
        icon: const Icon(Icons.phone_android_rounded),
        label: const Text('Continue with Mobile'),
        style: context.authenticationMethod(primary: context.isDarkMode),
      ),
      const SizedBox(height: 12),
      SwitchListTile.adaptive(
        key: const ValueKey('welcome-remember-device'),
        contentPadding: EdgeInsets.zero,
        title: const Text('Remember this device'),
        subtitle: Text(
          _rememberedUnlockAvailable
              ? 'Use fingerprint or passcode for Quick Unlock.'
              : 'Set up Quick Unlock in Profile → Security centre after signing in.',
        ),
        value: _rememberedUnlockAvailable && _showRememberedUnlock,
        onChanged: !_rememberedUnlockAvailable || _busy
            ? null
            : (value) => setState(() => _showRememberedUnlock = value),
      ),
      if (_rememberedUnlockAvailable && _showRememberedUnlock) ...[
        const SizedBox(height: 14),
        TextButton.icon(
          onPressed: _busy ? null : _quickUnlock,
          icon: Icon(
            widget.quickUnlockConfig!.hasBiometric
                ? Icons.fingerprint_rounded
                : Icons.pin_rounded,
          ),
          label: Text(
            widget.quickUnlockConfig!.hasBiometric
                ? 'Use fingerprint'
                : 'Enter passcode',
          ),
        ),
      ],
      if (_busy)
        const Padding(
          padding: EdgeInsets.only(top: 16),
          child: LinearProgressIndicator(),
        ),
      _errorWidget(),
    ],
  );

  Widget _credentialsCard() => Form(
    key: _credentialsKey,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _kind == _LoginKind.mobile
              ? 'Sign in with mobile number'
              : 'Sign in with email',
          style: _titleStyle,
        ),
        const SizedBox(height: 8),
        Text(
          _kind == _LoginKind.mobile
              ? 'Enter your verified mobile number and password.'
              : 'Enter your TradeX email and password.',
          style: _subtitleStyle,
        ),
        const SizedBox(height: 24),
        if (_kind == _LoginKind.mobile) ...[
          TextFormField(
            key: const Key('login_country'),
            controller: _country,
            readOnly: true,
            onTap: _busy ? null : _selectCountry,
            decoration: const InputDecoration(
              labelText: 'Country',
              prefixIcon: Icon(Icons.public_rounded),
              suffixIcon: Icon(Icons.keyboard_arrow_down_rounded),
            ),
          ),
          const SizedBox(height: 14),
          TextFormField(
            key: const Key('login_mobile'),
            controller: _phone,
            readOnly: _showingMaskedPhone,
            onTap: _showingMaskedPhone ? _editSavedPhone : null,
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumberNational],
            inputFormatters: _showingMaskedPhone
                ? null
                : [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(15),
                  ],
            decoration: InputDecoration(
              labelText: 'Mobile number',
              hintText: _countryCode == 'LK' ? '771234567' : 'Mobile number',
              prefixText: '+$_dialCode ',
              prefixIcon: const Icon(Icons.phone_android_rounded),
            ),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            validator: (_) {
              if (_nationalPhoneNumber.isEmpty) {
                return 'Mobile number is required.';
              }
              final full = '$_dialCode$_nationalPhoneNumber';
              if (_nationalPhoneNumber.length < 6 || full.length > 15) {
                return 'Enter a valid mobile number.';
              }
              return null;
            },
          ),
        ] else
          TextFormField(
            key: const Key('login_email'),
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.username, AutofillHints.email],
            decoration: const InputDecoration(
              labelText: 'Email address',
              prefixIcon: Icon(Icons.mail_outline),
            ),
            validator: (value) {
              final email = value?.trim() ?? '';
              if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
                return 'Enter a valid email address.';
              }
              return null;
            },
          ),
        const SizedBox(height: 14),
        TextFormField(
          key: const Key('login_password'),
          controller: _password,
          obscureText: _obscurePassword,
          autofillHints: const [AutofillHints.password],
          decoration: InputDecoration(
            labelText: 'Password',
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: IconButton(
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
          validator: (value) =>
              (value?.isEmpty ?? true) ? 'Password is required.' : null,
          onFieldSubmitted: (_) => _kind == _LoginKind.mobile
              ? _loginWithMobile()
              : _continueEmail(),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: widget.onForgotPassword,
            child: const Text('Forgot password?'),
          ),
        ),
        FilledButton(
          onPressed: _busy
              ? null
              : _kind == _LoginKind.mobile
              ? _loginWithMobile
              : _continueEmail,

          child: _busy
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Continue'),
        ),
        _errorWidget(),
      ],
    ),
  );

  Widget _totpCard() => Form(
    key: _totpKey,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(
          Icons.verified_user_outlined,
          size: 46,
          color: TradeXColorTones.amber520Variant1,
        ),
        const SizedBox(height: 14),
        const Text(
          'Verify it’s you',
          textAlign: TextAlign.center,
          style: _titleStyle,
        ),
        const SizedBox(height: 8),
        Text(
          _kind == _LoginKind.google
              ? 'Google account confirmed. Enter your TradeX authenticator code.'
              : 'Enter the code from your authenticator app to finish signing in.',
          textAlign: TextAlign.center,
          style: _subtitleStyle,
        ),
        const SizedBox(height: 24),
        TextFormField(
          key: const Key('login_totp'),
          controller: _totp,
          autofocus: true,
          textAlign: TextAlign.center,
          keyboardType: _useRecoveryCode
              ? TextInputType.text
              : TextInputType.number,
          inputFormatters: _useRecoveryCode
              ? null
              : [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
          decoration: InputDecoration(
            labelText: _useRecoveryCode
                ? 'Recovery code'
                : '6-digit authenticator code',
          ),
          validator: (value) {
            final code = value?.trim() ?? '';
            if (_useRecoveryCode) {
              return code.isEmpty ? 'Recovery code is required.' : null;
            }
            return RegExp(r'^\d{6}$').hasMatch(code)
                ? null
                : 'Enter the 6-digit code.';
          },
          onFieldSubmitted: (_) => _verifyTotp(),
        ),
        if (_kind == _LoginKind.email)
          Align(
            alignment: Alignment.center,
            child: TextButton(
              onPressed: () => setState(() {
                _useRecoveryCode = !_useRecoveryCode;
                _totp.clear();
                _error = null;
              }),
              child: Text(
                _useRecoveryCode
                    ? 'Use authenticator code'
                    : 'Use a recovery code instead',
              ),
            ),
          ),
        _errorWidget(),
        FilledButton(
          key: const Key('verify_totp'),
          onPressed: _busy ? null : _verifyTotp,

          child: _busy
              ? const SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Verify & Sign In'),
        ),
      ],
    ),
  );

  Widget _quickSetupCard() => Form(
    key: _setupKey,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(
          Icons.fingerprint_rounded,
          size: 54,
          color: TradeXColorTones.amber520Variant1,
        ),
        const SizedBox(height: 12),
        const Text(
          'Faster next time?',
          textAlign: TextAlign.center,
          style: _titleStyle,
        ),
        const SizedBox(height: 8),
        const Text(
          'Optional: set up fingerprint or a 4-digit PIN for Quick Unlock on this device.',
          textAlign: TextAlign.center,
          style: _subtitleStyle,
        ),
        const SizedBox(height: 18),
        CheckboxListTile(
          value: _enableFingerprint,
          contentPadding: EdgeInsets.zero,
          title: const Text('Use fingerprint'),
          secondary: const Icon(Icons.fingerprint),
          onChanged: _busy
              ? null
              : (value) => setState(() => _enableFingerprint = value ?? false),
        ),
        CheckboxListTile(
          value: _enablePin,
          contentPadding: EdgeInsets.zero,
          title: const Text('Use a 4-digit PIN'),
          secondary: const Icon(Icons.pin_outlined),
          onChanged: _busy
              ? null
              : (value) => setState(() => _enablePin = value ?? false),
        ),
        if (_enablePin) ...[
          TextFormField(
            key: const Key('quick_pin'),
            controller: _pin,
            obscureText: true,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(4),
            ],
            decoration: const InputDecoration(labelText: '4-digit PIN'),
            validator: (value) => RegExp(r'^\d{4}$').hasMatch(value ?? '')
                ? null
                : 'Enter a 4-digit PIN.',
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _pinConfirmation,
            obscureText: true,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(4),
            ],
            decoration: const InputDecoration(labelText: 'Confirm PIN'),
            validator: (value) =>
                value == _pin.text ? null : 'PINs do not match.',
          ),
        ],
        if (_enableFingerprint || _enablePin) ...[
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('quick_setup_totp'),
            controller: _setupTotp,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            decoration: const InputDecoration(
              labelText: 'Current authenticator code',
              helperText: 'Required to protect changes to Quick Unlock.',
            ),
            validator: (value) => RegExp(r'^\d{6}$').hasMatch(value ?? '')
                ? null
                : 'Enter the current 6-digit code.',
          ),
        ],
        _errorWidget(),
        FilledButton(
          key: const Key('save_quick_unlock'),
          onPressed: _busy ? null : _saveQuickSetup,

          child: Text(
            _enableFingerprint || _enablePin
                ? 'Enable & Continue'
                : 'Continue to TradeX',
          ),
        ),
        TextButton(
          onPressed: _busy ? null : widget.onAuthenticated,
          child: const Text('Not now'),
        ),
      ],
    ),
  );

  Widget _errorWidget() => _error == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.redAccent,
              fontWeight: TradeXTypography.semibold,
            ),
          ),
        );
}

const _titleStyle = TextStyle(
  fontSize: 25 * TradeXTypography.scale,
  fontWeight: TradeXTypography.extraBold,
  letterSpacing: -.4,
);
const _heroTitleStyle = TextStyle(
  color: TradeXColorTones.blue890Variant1,
  fontSize: TradeXTypography.headlineLarge,
  fontWeight: TradeXTypography.black,
  letterSpacing: -.8,
);
const _heroSubtitleStyle = TextStyle(
  color: TradeXColorTones.slate550,
  fontSize: 15 * TradeXTypography.scale,
  height: 1.45,
);
const _subtitleStyle = TextStyle(
  fontSize: TradeXTypography.bodyMedium,
  height: 1.45,
  color: TradeXColorTones.slate530,
);

class _BrandHeader extends StatelessWidget {
  const _BrandHeader();
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Image.asset(
        'assets/branding/tradex_logo.png',
        height: 104,
        errorBuilder: (_, _, _) => const Icon(
          Icons.candlestick_chart_rounded,
          size: 54,
          color: TradeXColorTones.amber520Variant1,
        ),
      ),
    ],
  );
}

class _AuthBackground extends StatelessWidget {
  const _AuthBackground({required this.dark});

  final bool dark;
  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: const _AuthBackdropPainter(),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: dark ? context.palette.background : null,
        gradient: dark
            ? null
            : const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  TradeXColorTones.blue20,
                  TradeXColorTones.slate40Variant1,
                  TradeXColorTones.blue20,
                ],
                stops: [0, .62, 1],
              ),
      ),
    ),
  );
}

class _AuthBackdropPainter extends CustomPainter {
  const _AuthBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final chart = Paint()
      ..color = TradeXColorTones.amber410Variant1.withValues(alpha: .08)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final chartPath = Path()
      ..moveTo(size.width * .63, size.height * .08)
      ..lineTo(size.width * .71, size.height * .055)
      ..lineTo(size.width * .76, size.height * .085)
      ..lineTo(size.width * .83, size.height * .035)
      ..lineTo(size.width * .9, size.height * .06)
      ..lineTo(size.width, size.height * .025);
    canvas.drawPath(chartPath, chart);

    final wave = Paint()
      ..color = TradeXColorTones.amber380.withValues(alpha: .07)
      ..style = PaintingStyle.fill;
    final wavePath = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * .92)
      ..quadraticBezierTo(
        size.width * .22,
        size.height * .87,
        size.width * .42,
        size.height * .93,
      )
      ..quadraticBezierTo(
        size.width * .68,
        size.height,
        size.width,
        size.height * .91,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(wavePath, wave);
  }

  @override
  bool shouldRepaint(covariant _AuthBackdropPainter oldDelegate) => false;
}
