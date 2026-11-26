class AppException implements Exception {
  AppException(this.message, {this.code, this.cause});

  final String message;
  final String? code;
  final Object? cause;

  @override
  String toString() => message;
}

class BusinessRuleException extends AppException {
  BusinessRuleException(super.message, {super.code});
}

class AuthException extends AppException {
  AuthException(super.message, {super.code, super.cause});
}

class SyncConflictException extends AppException {
  SyncConflictException(super.message, {super.code, super.cause});
}
