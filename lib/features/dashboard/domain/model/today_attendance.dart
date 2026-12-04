enum AttendanceDayStatus { notCheckedIn, checkedIn, checkedOut }

class TodayAttendance {
  final AttendanceDayStatus status;
  final DateTime? checkInTime;
  final DateTime? checkOutTime;

  const TodayAttendance({required this.status, this.checkInTime, this.checkOutTime});

  factory TodayAttendance.fromJson(Map<String, dynamic> json) {
    final status = switch (json['status'] as String? ?? 'Not Checked In') {
      'Checked In' => AttendanceDayStatus.checkedIn,
      'Checked Out' => AttendanceDayStatus.checkedOut,
      _ => AttendanceDayStatus.notCheckedIn,
    };
    return TodayAttendance(
      status: status,
      checkInTime: json['checkInTime'] != null ? DateTime.parse(json['checkInTime'] as String) : null,
      checkOutTime: json['checkOutTime'] != null ? DateTime.parse(json['checkOutTime'] as String) : null,
    );
  }

  /// Elapsed time since check-in, or the full check-in-to-check-out span
  /// once checked out. Zero if not checked in at all.
  Duration get workingDuration {
    if (checkInTime == null) return Duration.zero;
    final end = checkOutTime ?? DateTime.now().toUtc();
    return end.difference(checkInTime!);
  }
}

class AttendanceRecordSummary {
  final DateTime timestampUtc;
  final String type; // 'check_in' | 'check_out'

  const AttendanceRecordSummary({required this.timestampUtc, required this.type});

  factory AttendanceRecordSummary.fromJson(Map<String, dynamic> json) {
    return AttendanceRecordSummary(
      timestampUtc: DateTime.parse(json['timestampUtc'] as String),
      type: json['type'] as String,
    );
  }
}
