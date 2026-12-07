import 'package:flutter/material.dart';

import '../domain/repositories/auth_repositories.dart';
import 'widgets/auth_form_components.dart';

import 'package:tradex_mobile/core/theme/tradex_design_system.dart';

class RegistrationAgreementsScreen extends StatefulWidget {
  const RegistrationAgreementsScreen({
    super.key,
    required this.onBack,
    required this.onAccept,
    required this.onReadLegalPolicy,
  });
  final VoidCallback onBack;
  final Future<void> Function() onAccept;
  final Future<RegistrationLegalPolicy> Function(String type) onReadLegalPolicy;
  @override
  State<RegistrationAgreementsScreen> createState() =>
      _RegistrationAgreementsScreenState();
}

class _RegistrationAgreementsScreenState
    extends State<RegistrationAgreementsScreen> {
  bool _risk = false, _disclaimer = false, _terms = false, _loading = false;

  Future<void> _view(String type, String title) async {
    showDialog<void>(
      context: context,
      builder: (context) => FutureBuilder<RegistrationLegalPolicy>(
        future: widget.onReadLegalPolicy(type),
        builder: (context, snapshot) => AlertDialog(
          title: Text(snapshot.data?.title ?? title),
          content: SizedBox(
            width: double.maxFinite,
            height: MediaQuery.sizeOf(context).height * .55,
            child: snapshot.connectionState != ConnectionState.done
                ? const Center(child: CircularProgressIndicator())
                : snapshot.hasError
                ? const Center(child: Text('Unable to load this agreement.'))
                : SingleChildScrollView(
                    child: SelectableText(snapshot.data!.content),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _accept() async {
    if (!_risk || !_disclaimer || !_terms) return;
    setState(() => _loading = true);
    try {
      await widget.onAccept();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _row(
    bool value,
    ValueChanged<bool?> changed,
    String text,
    String type,
  ) => CheckboxListTile(
    value: value,
    onChanged: changed,
    controlAffinity: ListTileControlAffinity.leading,
    contentPadding: EdgeInsets.zero,
    title: Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 13 * TradeXTypography.scale),
          ),
        ),
        TextButton(
          onPressed: () => _view(type, text),
          child: const Text('View'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => TradeXAuthPage(
    title: 'Review Agreements',
    subtitle: 'Review and accept all three agreements to continue.',
    onBack: widget.onBack,
    securityDecor: true,
    centerContentVertically: true,
    child: Column(
      children: [
        _row(
          _risk,
          (v) => setState(() => _risk = v ?? false),
          'I understand that I trade at my own risk.',
          'TRADING_RISK_DISCLOSURE',
        ),
        _row(
          _disclaimer,
          (v) => setState(() => _disclaimer = v ?? false),
          'I have read the Trade Disclaimer.',
          'TRADING_RISK_DISCLOSURE',
        ),
        _row(
          _terms,
          (v) => setState(() => _terms = v ?? false),
          'I accept the Terms & Conditions.',
          'TERMS_OF_SERVICE',
        ),
        const SizedBox(height: 16),
        TradeXGoldButton(
          label: 'Accept & Continue',
          loading: _loading,
          onPressed: () => _accept(),
        ),
      ],
    ),
  );
}
