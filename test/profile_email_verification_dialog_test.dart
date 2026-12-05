import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tradex_mobile/core/domain/api_gateway.dart';
import 'package:tradex_mobile/features/profile/presentation/profile_completion_screen.dart';

void main() {
  testWidgets('email and OTP are verified in the same popup', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1200);
    addTearDown(tester.view.reset);
    final api = _ProfileApi();

    await tester.pumpWidget(
      MaterialApp(home: ProfileCompletionScreen(apiClient: api)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Email unavailable?'), findsNothing);
    final addEmail = find.text('Add and verify email');
    await tester.ensureVisible(addEmail);
    await tester.tap(addEmail);
    await tester.pumpAndSettle();

    expect(find.text('Add & Verify Email'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('profile-email-input')),
      'member@example.com',
    );
    await tester.tap(find.byKey(const ValueKey('send-profile-email-otp')));
    await tester.pumpAndSettle();

    expect(find.text('Add & Verify Email'), findsOneWidget);
    expect(find.byKey(const ValueKey('profile-email-input')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('profile-email-otp-input')),
      findsOneWidget,
    );
    expect(api.requestedEmail, 'member@example.com');

    await tester.enterText(
      find.byKey(const ValueKey('profile-email-otp-input')),
      '123456',
    );
    await tester.tap(find.byKey(const ValueKey('verify-profile-email-otp')));
    await tester.pumpAndSettle();

    expect(api.confirmedOtp, '123456');
    expect(find.text('Add & Verify Email'), findsNothing);
    expect(find.text('Email verified successfully.'), findsOneWidget);
    expect(find.text('Email unavailable?'), findsOneWidget);
  });
}

class _ProfileApi implements ApiGateway {
  String? requestedEmail;
  String? confirmedOtp;
  bool verified = false;

  @override
  Future<Map<String, dynamic>> getJson(String path) async {
    expect(path, '/api/v1/profile/completion');
    return {
      'data': {
        'completion_percent': verified ? 100 : 75,
        'full_name': 'TradeX Member',
        'name_locked': true,
        'country_code': 'LK',
        'country_change_available': false,
        'date_of_birth': null,
        'address': null,
        'email_verified': verified,
        'email': verified ? requestedEmail : null,
        'has_password': true,
        'email_recovery_available': true,
      },
    };
  }

  @override
  Future<Map<String, dynamic>> postJson(
    String path,
    Map<String, dynamic> body,
  ) async {
    if (path == '/api/v1/profile/completion/email/request') {
      requestedEmail = body['email']?.toString();
      return {
        'data': {'challenge_id': 'challenge-1', 'challenge_token': 'token-1'},
      };
    }
    expect(path, '/api/v1/profile/completion/email/confirm');
    expect(body['challenge_id'], 'challenge-1');
    expect(body['challenge_token'], 'token-1');
    confirmedOtp = body['otp_code']?.toString();
    verified = true;
    return const {'data': {}};
  }

  @override
  Future<void> clearOfflineData() async {}

  @override
  Future<Map<String, dynamic>> deleteJson(String path) =>
      throw UnimplementedError();

  @override
  Future<Uint8List> getBytes(String path) => throw UnimplementedError();

  @override
  Future<Map<String, dynamic>> getJsonCacheFirst(String path) =>
      throw UnimplementedError();

  @override
  Future<Map<String, dynamic>> patchJson(
    String path,
    Map<String, dynamic> body,
  ) => throw UnimplementedError();

  @override
  Future<Map<String, dynamic>> postJsonWithHeaders(
    String path,
    Map<String, dynamic> body,
    Map<String, String> headers,
  ) => throw UnimplementedError();

  @override
  Future<Map<String, dynamic>> postMultipart(
    String path,
    Map<String, dynamic> fields,
    Map<String, String> filePaths,
  ) => throw UnimplementedError();

  @override
  Future<Map<String, dynamic>> postMultipartWithHeaders(
    String path,
    Map<String, dynamic> fields,
    Map<String, String> filePaths,
    Map<String, String> headers,
  ) => throw UnimplementedError();

  @override
  Future<Map<String, dynamic>> publicPost(
    String path,
    Map<String, dynamic> body,
  ) => throw UnimplementedError();

  @override
  Future<Map<String, dynamic>> putJson(
    String path,
    Map<String, dynamic> body,
  ) => throw UnimplementedError();
}
