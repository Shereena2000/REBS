import '../../dashboard/domain/model/today_attendance.dart';
import '../domain/model/attendance_event.dart';

enum AttendancePageStatus { loading, ready, error }

class AttendanceState {
  final AttendancePageStatus status;
  final AttendanceDayStatus todayStatus;
  final List<AttendanceEvent> pendingEvents;
  final bool isOnline;
  final bool isSubmitting;
  final bool isSyncing;
  final String? message;
  final String? errorMessage;

  const AttendanceState({
    this.status = AttendancePageStatus.loading,
    this.todayStatus = AttendanceDayStatus.notCheckedIn,
    this.pendingEvents = const [],
    this.isOnline = true,
    this.isSubmitting = false,
    this.isSyncing = false,
    this.message,
    this.errorMessage,
  });

  AttendanceState copyWith({
    AttendancePageStatus? status,
    AttendanceDayStatus? todayStatus,
    List<AttendanceEvent>? pendingEvents,
    bool? isOnline,
    bool? isSubmitting,
    bool? isSyncing,
    String? message,
    String? errorMessage,
  }) {
    return AttendanceState(
      status: status ?? this.status,
      todayStatus: todayStatus ?? this.todayStatus,
      pendingEvents: pendingEvents ?? this.pendingEvents,
      isOnline: isOnline ?? this.isOnline,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      isSyncing: isSyncing ?? this.isSyncing,
      message: message,
      errorMessage: errorMessage,
    );
  }
}
