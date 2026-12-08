abstract interface class UserFacingException implements Exception {
  String get message;
  int? get statusCode;
  String? get code;
}

class UserFacingFailure implements UserFacingException {
  const UserFacingFailure({required this.message, this.statusCode, this.code});
  @override
  final String message;
  @override
  final int? statusCode;
  @override
  final String? code;
}

String userFacingErrorMessage(Object? error) {
  if (error is UserFacingException && isSafeDisplayText(error.message)) {
    return error.message;
  }
  return 'Something went wrong. Please try again.';
}

bool isSafeDisplayText(String value) {
  if (value.trim().isEmpty) return false;
  return !_technicalDetail.hasMatch(value);
}

final _technicalDetail = RegExp(
  r'https?://|(?:^|[\s(])/?api/v\d+(?:/|[\s).,]|$)|'
  r'sqlstate|stack trace|no query results for model|'
  r'(?:Illuminate|App|Symfony)\\|(?:Socket|Client|Dio|Format|Platform)Exception|'
  r'\b(?:route|endpoint)\b.*\b(?:not found|not defined|missing)\b|'
  r'\b[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}\b',
  caseSensitive: false,
);
