enum AttendanceEventType { checkIn, checkOut }

enum AttendanceSyncStatus { pending, synced, rejected }

/// One check-in or check-out action. [clientEventId] is generated once, at
/// the moment the user taps the button, and is sent unchanged on every
/// retry — it's the idempotency key the mock server uses to recognise a
/// resend and avoid creating a duplicate record. [sequence] is the ordering
/// authority for the sync engine, assigned once at creation.
class AttendanceEvent {
  final String clientEventId;
  final AttendanceEventType type;
  final String employeeId;
  final DateTime timestampUtc;
  final double latitude;
  final double longitude;
  final int sequence;
  final AttendanceSyncStatus syncStatus;
  final String? rejectionReason;
  final int retryCount;

  const AttendanceEvent({
    required this.clientEventId,
    required this.type,
    required this.employeeId,
    required this.timestampUtc,
    required this.latitude,
    required this.longitude,
    required this.sequence,
    this.syncStatus = AttendanceSyncStatus.pending,
    this.rejectionReason,
    this.retryCount = 0,
  });

  AttendanceEvent copyWith({
    AttendanceSyncStatus? syncStatus,
    String? rejectionReason,
    int? retryCount,
  }) {
    return AttendanceEvent(
      clientEventId: clientEventId,
      type: type,
      employeeId: employeeId,
      timestampUtc: timestampUtc,
      latitude: latitude,
      longitude: longitude,
      sequence: sequence,
      syncStatus: syncStatus ?? this.syncStatus,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      retryCount: retryCount ?? this.retryCount,
    );
  }

  static String _typeToString(AttendanceEventType type) => type == AttendanceEventType.checkIn ? 'check_in' : 'check_out';

  static AttendanceEventType _typeFromString(String value) => value == 'check_in' ? AttendanceEventType.checkIn : AttendanceEventType.checkOut;

  static String _statusToString(AttendanceSyncStatus status) => switch (status) {
        AttendanceSyncStatus.pending => 'pending',
        AttendanceSyncStatus.synced => 'synced',
        AttendanceSyncStatus.rejected => 'rejected',
      };

  static AttendanceSyncStatus _statusFromString(String? value) => switch (value) {
        'synced' => AttendanceSyncStatus.synced,
        'rejected' => AttendanceSyncStatus.rejected,
        _ => AttendanceSyncStatus.pending,
      };

  /// How this event is stored in the local outbox (Hive).
  Map<String, dynamic> toStorageMap() {
    return {
      'clientEventId': clientEventId,
      'type': _typeToString(type),
      'employeeId': employeeId,
      'timestampUtc': timestampUtc.toIso8601String(),
      'latitude': latitude,
      'longitude': longitude,
      'sequence': sequence,
      'syncStatus': _statusToString(syncStatus),
      'rejectionReason': rejectionReason,
      'retryCount': retryCount,
    };
  }

  factory AttendanceEvent.fromStorageMap(Map<String, dynamic> map) {
    return AttendanceEvent(
      clientEventId: map['clientEventId'] as String,
      type: _typeFromString(map['type'] as String),
      employeeId: map['employeeId'] as String,
      timestampUtc: DateTime.parse(map['timestampUtc'] as String),
      latitude: (map['latitude'] as num).toDouble(),
      longitude: (map['longitude'] as num).toDouble(),
      sequence: map['sequence'] as int,
      syncStatus: _statusFromString(map['syncStatus'] as String?),
      rejectionReason: map['rejectionReason'] as String?,
      retryCount: (map['retryCount'] as int?) ?? 0,
    );
  }

  /// The JSON body sent to `POST /attendance/events`.
  Map<String, dynamic> toRequestJson() {
    return {
      'clientEventId': clientEventId,
      'type': _typeToString(type),
      'employeeId': employeeId,
      'timestampUtc': timestampUtc.toIso8601String(),
      'latitude': latitude,
      'longitude': longitude,
    };
  }
}
