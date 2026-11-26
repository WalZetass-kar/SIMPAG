import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/constants/app_roles.dart';

class SyncMetadata {
  const SyncMetadata({
    required this.createdAt,
    required this.updatedAt,
    required this.createdBy,
    required this.syncStatus,
    required this.deviceId,
    required this.operationId,
  });

  final DateTime createdAt;
  final DateTime updatedAt;
  final String createdBy;
  final SyncStatus syncStatus;
  final String deviceId;
  final String operationId;

  SyncMetadata copyWith({
    DateTime? createdAt,
    DateTime? updatedAt,
    String? createdBy,
    SyncStatus? syncStatus,
    String? deviceId,
    String? operationId,
  }) {
    return SyncMetadata(
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      createdBy: createdBy ?? this.createdBy,
      syncStatus: syncStatus ?? this.syncStatus,
      deviceId: deviceId ?? this.deviceId,
      operationId: operationId ?? this.operationId,
    );
  }

  Map<String, dynamic> toFirestore({bool useServerTimestampForUpdate = true}) {
    return {
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': useServerTimestampForUpdate
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(updatedAt),
      'localUpdatedAt': updatedAt.millisecondsSinceEpoch,
      'createdBy': createdBy,
      'syncStatus': SyncStatus.synced.value,
      'deviceId': deviceId,
      'operationId': operationId,
    };
  }

  static SyncMetadata fromFirestore(Map<String, dynamic> data) {
    return SyncMetadata(
      createdAt: parseTimestamp(data['createdAt']),
      updatedAt: parseTimestamp(data['updatedAt'], fallbackEpoch: data['localUpdatedAt']),
      createdBy: (data['createdBy'] as String?) ?? '',
      syncStatus: SyncStatus.fromValue((data['syncStatus'] as String?) ?? 'synced'),
      deviceId: (data['deviceId'] as String?) ?? '',
      operationId: (data['operationId'] as String?) ?? '',
    );
  }

  static DateTime parseTimestamp(dynamic raw, {dynamic fallbackEpoch}) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
    if (raw is String) return DateTime.tryParse(raw) ?? DateTime.now();
    if (fallbackEpoch is int) {
      return DateTime.fromMillisecondsSinceEpoch(fallbackEpoch);
    }
    return DateTime.now();
  }
}
