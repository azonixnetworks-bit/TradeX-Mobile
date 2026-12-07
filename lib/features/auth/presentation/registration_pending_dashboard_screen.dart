import 'package:flutter/material.dart';
import 'package:tradex_mobile/core/theme/tradex_design_system.dart';
import 'package:tradex_mobile/core/theme/tradex_colors.dart';

/// Read-only onboarding preview: no authenticated dashboard API is accessed.
class RegistrationPendingDashboardScreen extends StatefulWidget {
  const RegistrationPendingDashboardScreen({
    super.key,
    required this.email,
    required this.onVerifyNow,
    required this.onExit,
  });

  final String email;
  final VoidCallback onVerifyNow;
  final VoidCallback onExit;

  @override
  State<RegistrationPendingDashboardScreen> createState() =>
      _RegistrationPendingDashboardScreenState();
}

class _RegistrationPendingDashboardScreenState
    extends State<RegistrationPendingDashboardScreen> {
  bool _dialogShown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_dialogShown) {
        _dialogShown = true;
        _showVerificationDialog();
      }
    });
  }

  Future<void> _showVerificationDialog() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22 * TradeXRadii.scale),
        ),
        icon: const Icon(
          Icons.verified_user_outlined,
          color: TradeXColorTones.amber580Variant3,
        ),
        title: const Text(
          'Complete Your Verification',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: TradeXTypography.titleLarge,
            fontWeight: TradeXTypography.extraBold,
          ),
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your account registration is pending. Verify your identity to unlock all TradeX features.',
            ),
            SizedBox(height: 18),
            _VerificationPreviewRow(Icons.mail_outline, 'Email Verification'),
            _VerificationPreviewRow(Icons.sms_outlined, 'SMS Verification'),
            _VerificationPreviewRow(
              Icons.shield_outlined,
              'Authenticator Setup',
            ),
            SizedBox(height: 10),
            Text(
              'Trading, payments, account access and private dashboard data remain locked.',
              style: TextStyle(
                color: TradeXColorTones.neutral540,
                fontSize: TradeXTypography.bodySmall,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Complete Later'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              widget.onVerifyNow();
            },
            child: const Text(
              'Verify Now',
              style: TextStyle(color: Colors.black),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          children: [
            Row(
              children: [
                Image.asset(
                  'assets/branding/trade_x_wordmark.png',
                  width: 138,
                  height: 44,
                  fit: BoxFit.contain,
                ),
                const Spacer(),
                TextButton(
                  onPressed: widget.onExit,
                  child: const Text('Sign In'),
                ),
              ],
            ),
            const SizedBox(height: 28),
            const Text(
              'TradeX Dashboard',
              style: TextStyle(
                fontSize: 28 * TradeXTypography.scale,
                fontWeight: TradeXTypography.extraBold,
                color: TradeXColorTones.blue890Variant1,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              widget.email,
              style: const TextStyle(color: TradeXColorTones.slate540),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(TradeXRadii.lg),
                gradient: const LinearGradient(
                  colors: [
                    TradeXColorTones.amber120,
                    TradeXColorTones.amber40Variant4,
                  ],
                ),
                border: Border.all(color: TradeXColorTones.amber320Variant1),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.lock_clock_outlined,
                        color: TradeXColorTones.amber680Variant2,
                      ),
                      SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          'Verification pending',
                          softWrap: true,
                          style: TextStyle(
                            fontWeight: TradeXTypography.extraBold,
                            fontSize: 17 * TradeXTypography.scale,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 10),
                  Text(
                    'This is a limited dashboard preview. Your registration has started, but no authenticated session has been issued.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),
            const Text(
              'Discover TradeX',
              style: TextStyle(
                fontSize: TradeXTypography.titleLarge,
                fontWeight: TradeXTypography.extraBold,
              ),
            ),
            const SizedBox(height: 14),
            const _LockedPreviewCard(
              icon: Icons.school_outlined,
              title: 'Learning Courses',
              description: 'Unlock your learning progress after verification',
            ),
            const SizedBox(height: 12),
            const _LockedPreviewCard(
              icon: Icons.show_chart_rounded,
              title: 'Trade Ideas & Market Insights',
              description: 'Complete verification to access account features',
            ),
            const SizedBox(height: 12),
            const _LockedPreviewCard(
              icon: Icons.book_outlined,
              title: 'Trade Journal & Trading Tools',
              description:
                  'Your personal tools become available after secure sign-in',
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: widget.onVerifyNow,
              icon: const Icon(Icons.verified_user_outlined),
              label: const Text('Complete Verification'),
            ),
          ],
        ),
      ),
    );
  }
}

class _VerificationPreviewRow extends StatelessWidget {
  const _VerificationPreviewRow(this.icon, this.title);

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) => ListTile(
    dense: true,
    visualDensity: VisualDensity.compact,
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon, size: 20, color: TradeXColorTones.amber580Variant3),
    title: Text(title, softWrap: true),
    subtitle: const Text(
      'Pending',
      style: TextStyle(
        color: TradeXColorTones.amber700Variant2,
        fontSize: TradeXTypography.caption,
      ),
    ),
  );
}

class _LockedPreviewCard extends StatelessWidget {
  const _LockedPreviewCard({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: context.cardDecoration(),
    child: Row(
      children: [
        Icon(icon, color: TradeXColorTones.amber580Variant3, size: 27),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(fontWeight: TradeXTypography.extraBold),
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: const TextStyle(
                  fontSize: TradeXTypography.bodySmall,
                  color: TradeXColorTones.slate540,
                ),
              ),
            ],
          ),
        ),
        const Icon(
          Icons.lock_outline,
          color: TradeXColorTones.slate350Variant2,
          size: 19,
        ),
      ],
    ),
  );
}
