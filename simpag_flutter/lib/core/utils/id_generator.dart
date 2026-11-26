import 'package:uuid/uuid.dart';

class IdGenerator {
  IdGenerator._();

  static const Uuid _uuid = Uuid();

  static String newUuid() => _uuid.v4();

  static String newOperationId() => _uuid.v4();

  /// Generates a consistent, unique, human-readable transaction ID backed by UUID entropy.
  /// Format: TRX-YYYYMMDD-XXXXXX
  static String newTransactionCode(DateTime now) {
    final y = now.year.toString();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    final shortHex = _uuid.v4().replaceAll('-', '').substring(0, 6).toUpperCase();
    return 'TRX-$y$m$d-$shortHex';
  }
}
