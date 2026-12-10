import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tradex_mobile/core/auth/secure_session_store.dart';
import 'package:tradex_mobile/core/device/device_identity.dart';
import 'package:tradex_mobile/core/network/tradex_api_client.dart';
import 'package:tradex_mobile/core/profile/local_profile_photo_store.dart';
import 'package:tradex_mobile/core/domain/profile_photo_store.dart';
import 'package:tradex_mobile/core/preferences/app_preferences.dart';
import 'package:tradex_mobile/features/auth/data/auth_repository.dart';
import 'package:tradex_mobile/features/home/presentation/home_dashboard_screen.dart';
import 'package:tradex_mobile/features/home/home_dependencies.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('profile main menus expand and collapse their grouped options', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await AppPreferences.instance.load();
    await AppPreferences.instance.setDashboardTab(5);
    final store = SecureSessionStore();
    final device = DeviceIdentity(store);
    final api = _ProfileMenuApiClient(store, device, languageCode: ' TA ');

    await tester.pumpWidget(
      MaterialApp(
        home: HomeDashboardScreen(
          onLogout: () async {},
          onForgetDevice: () async {},
          onLogoutAll: () async {},
          dependencies: HomeDependencies(
            api,
            AuthRepository(api, store, device),
            profilePhotoStore: _MemoryProfilePhotoStore(),
          ),
        ),
      ),
    );
    await _pumpUntilFound(
      tester,
      find.byKey(const ValueKey('profile-main-account')),
    );

    expect(find.byKey(const ValueKey('profile-main-account')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('profile-main-withdrawal')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('profile-main-security')), findsOneWidget);
    expect(find.byKey(const ValueKey('profile-main-kyc')), findsOneWidget);
    expect(find.byKey(const ValueKey('profile-main-help')), findsOneWidget);
    for (final section in const [
      'account',
      'withdrawal',
      'security',
      'kyc',
      'help',
    ]) {
      expect(
        find.byKey(ValueKey('profile-section-card-$section')),
        findsOneWidget,
      );
    }
    expect(find.text('Mobile Number'), findsNothing);
    expect(find.text('PayPal'), findsNothing);
    expect(find.text('Authenticator protected'), findsNothing);
    expect(find.text('Support centre'), findsNothing);

    await _openAndVerify(
      tester,
      const ValueKey('profile-main-account'),
      const [
        'profile@example.test',
        'Mobile Number',
        'Learning language',
        'Tamil',
        'Appearance',
      ],
      excludedOptions: const ['English', 'Sinhala', 'Language code'],
    );
    await _openAndVerify(
      tester,
      const ValueKey('profile-main-withdrawal'),
      const ['PayPal', 'Binance', 'USDT TRC20', 'Bank account'],
    );
    await _openAndVerify(
      tester,
      const ValueKey('profile-main-security'),
      const [
        'Authenticator protected',
        'Trusted devices',
        'Fingerprint: Not added',
        'Passcode: Not added',
      ],
    );
    await _openAndVerify(tester, const ValueKey('profile-main-help'), const [
      'Support centre',
      'Sign out',
      'Sign out and forget this device',
      'Sign out from all devices',
    ]);

    await tester.ensureVisible(find.byKey(const ValueKey('profile-main-kyc')));
    await tester.tap(find.byKey(const ValueKey('profile-main-kyc')));
    await tester.pumpAndSettle();
    expect(find.text('KYC Document Submission'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('profile photo loads securely and removal is server backed', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await AppPreferences.instance.load();
    await AppPreferences.instance.setDashboardTab(5);
    final store = SecureSessionStore();
    final device = DeviceIdentity(store);
    final api = _ProfileMenuApiClient(store, device, withPhoto: true);

    await tester.pumpWidget(
      MaterialApp(
        home: HomeDashboardScreen(
          onLogout: () async {},
          onForgetDevice: () async {},
          onLogoutAll: () async {},
          dependencies: HomeDependencies(
            api,
            AuthRepository(api, store, device),
            profilePhotoStore: _MemoryProfilePhotoStore(),
          ),
        ),
      ),
    );
    await _pumpUntilFound(
      tester,
      find.byKey(const ValueKey('profile-photo-avatar')),
    );

    expect(api.bytePaths, contains('/api/v1/profile/settings/photo?v=7'));

    await tester.tap(find.byKey(const ValueKey('profile-photo-avatar')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove profile picture'));
    await tester.pumpAndSettle();

    expect(api.deletedPaths, contains('/api/v1/profile/settings/photo'));
    expect(find.text('Profile picture removed.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('profile reminders appear in profile then 2FA order', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await AppPreferences.instance.load();
    await AppPreferences.instance.setDashboardTab(5);

    Future<void> showProfile(_ProfileMenuApiClient api) async {
      final store = api.testSessionStore;
      await tester.pumpWidget(
        MaterialApp(
          home: HomeDashboardScreen(
            key: ValueKey(
              'profile-${api.completionPercent}-${api.totpConfirmed}',
            ),
            onLogout: () async {},
            onForgetDevice: () async {},
            onLogoutAll: () async {},
            dependencies: HomeDependencies(
              api,
              AuthRepository(api, store, api.testDeviceIdentity),
              profilePhotoStore: _MemoryProfilePhotoStore(),
            ),
          ),
        ),
      );
      await _pumpUntilFound(
        tester,
        find.byKey(const ValueKey('profile-main-account')),
      );
    }

    final firstStore = SecureSessionStore();
    final firstApi = _ProfileMenuApiClient(
      firstStore,
      DeviceIdentity(firstStore),
      completionPercent: 75,
      totpConfirmed: false,
    );
    await showProfile(firstApi);
    expect(find.text('Complete your profile'), findsOneWidget);
    expect(find.text('Set up 2FA'), findsNothing);
    expect(find.byKey(const ValueKey('profile-attention-dot')), findsOneWidget);

    final secondStore = SecureSessionStore();
    final secondApi = _ProfileMenuApiClient(
      secondStore,
      DeviceIdentity(secondStore),
      completionPercent: 100,
      totpConfirmed: false,
    );
    await showProfile(secondApi);
    expect(find.text('Complete your profile'), findsNothing);
    expect(find.text('Set up 2FA'), findsOneWidget);
    expect(find.byKey(const ValueKey('profile-attention-dot')), findsOneWidget);
  });
}

Future<void> _openAndVerify(
  WidgetTester tester,
  Key menuKey,
  List<String> expectedOptions, {
  List<String> excludedOptions = const [],
}) async {
  final menu = find.byKey(menuKey);
  await tester.ensureVisible(menu);
  await tester.tap(menu);
  await tester.pumpAndSettle();
  expect(
    find.descendant(
      of: menu,
      matching: find.byIcon(Icons.keyboard_arrow_down_rounded),
    ),
    findsOneWidget,
  );
  for (final option in expectedOptions) {
    expect(find.text(option), findsAtLeastNWidgets(1));
  }
  for (final option in excludedOptions) {
    expect(find.text(option), findsNothing);
  }
  await tester.tap(menu);
  await tester.pumpAndSettle();
  expect(
    find.descendant(
      of: menu,
      matching: find.byIcon(Icons.chevron_right_rounded),
    ),
    findsOneWidget,
  );
  for (final option in expectedOptions.skip(1)) {
    expect(find.text(option), findsNothing);
  }
}

Future<void> _pumpUntilFound(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 30; attempt++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) return;
  }
  final visibleText = tester
      .widgetList<Text>(find.byType(Text))
      .map((widget) => widget.data)
      .whereType<String>()
      .toList();
  fail('Profile menu did not load. Visible text: $visibleText');
}

class _ProfileMenuApiClient extends TradeXApiClient {
  _ProfileMenuApiClient(
    this.testSessionStore,
    this.testDeviceIdentity, {
    this.withPhoto = false,
    this.completionPercent = 100,
    this.totpConfirmed = true,
    this.languageCode = 'en',
  }) : super(testSessionStore, testDeviceIdentity);

  final bool withPhoto;
  final int completionPercent;
  final bool totpConfirmed;
  final String languageCode;
  final SecureSessionStore testSessionStore;
  final DeviceIdentity testDeviceIdentity;
  bool photoRemoved = false;
  final bytePaths = <String>[];
  final deletedPaths = <String>[];

  @override
  Future<Uint8List> getBytes(String path) async {
    bytePaths.add(path);
    return base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAusB9Y9ZlB8AAAAASUVORK5CYII=',
    );
  }

  @override
  Future<Map<String, dynamic>> deleteJson(String path) async {
    deletedPaths.add(path);
    photoRemoved = true;
    return <String, dynamic>{
      'data': <String, dynamic>{
        'profile_photo': <String, dynamic>{
          'available': false,
          'version': 8,
          'endpoint': null,
        },
      },
    };
  }

  @override
  Future<Map<String, dynamic>> getJson(String path) async {
    if (path == '/api/v1/profile/completion') {
      return <String, dynamic>{
        'data': <String, dynamic>{'completion_percent': completionPercent},
      };
    }
    if (path == '/api/v1/dashboard') {
      return <String, dynamic>{
        'data': <String, dynamic>{
          'account': <String, dynamic>{'premium_access': true},
        },
      };
    }
    if (path == '/api/v1/profile/settings') {
      return <String, dynamic>{
        'data': <String, dynamic>{
          'profile': <String, dynamic>{
            'identity': <String, dynamic>{
              'name': 'Profile Tester',
              'email': 'profile@example.test',
              'country_code': 'LK',
              'account_type': 'PREMIUM',
              'referral_code': 'TEST123',
            },
            'contact': <String, dynamic>{
              'whatsapp_number': '+94771234567',
              'whatsapp_verified': true,
              'telegram_username': 'profile_test',
            },
            'preferences': <String, dynamic>{'language_code': languageCode},
            'photo': <String, dynamic>{
              'available': withPhoto && !photoRemoved,
              'version': withPhoto ? (photoRemoved ? 8 : 7) : 0,
              'endpoint': withPhoto && !photoRemoved
                  ? '/api/v1/profile/settings/photo'
                  : null,
            },
            'security': <String, dynamic>{'totp_confirmed': totpConfirmed},
            'financial': <String, dynamic>{
              'paypal': <String, dynamic>{
                'configured': false,
                'email_masked': null,
              },
              'binance': <String, dynamic>{
                'configured': false,
                'email_masked': null,
              },
              'usdt_trc20': <String, dynamic>{
                'configured': false,
                'address_masked': null,
              },
              'bank': <String, dynamic>{
                'configured': false,
                'account_masked': null,
              },
            },
          },
          'account_security': <String, dynamic>{
            'verification': <String, dynamic>{'email_verified': true},
          },
        },
      };
    }
    throw StateError('Unexpected GET $path');
  }
}

class _MemoryProfilePhotoStore extends LocalProfilePhotoStore {
  CachedProfilePhoto? cached;

  @override
  Future<CachedProfilePhoto?> read(String accountEmail) async => cached;

  @override
  Future<Uint8List> saveBytes({
    required String accountEmail,
    required Uint8List bytes,
    required int version,
  }) async {
    cached = CachedProfilePhoto(bytes: bytes, version: version);
    return bytes;
  }

  @override
  Future<void> remove(String accountEmail) async => cached = null;
}
