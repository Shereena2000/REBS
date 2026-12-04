import '../domain/model/employee.dart';
import '../domain/model/today_attendance.dart';

enum DashboardStatus { loading, loaded, error }

class DashboardState {
  final DashboardStatus status;
  final Employee? employee;
  final TodayAttendance? today;
  final List<AttendanceRecordSummary> recentAttendance;
  final int? leaveBalance;
  final bool isOffline;
  final String? errorMessage;

  const DashboardState({
    this.status = DashboardStatus.loading,
    this.employee,
    this.today,
    this.recentAttendance = const [],
    this.leaveBalance,
    this.isOffline = false,
    this.errorMessage,
  });

  DashboardState copyWith({
    DashboardStatus? status,
    Employee? employee,
    TodayAttendance? today,
    List<AttendanceRecordSummary>? recentAttendance,
    int? leaveBalance,
    bool? isOffline,
    String? errorMessage,
  }) {
    return DashboardState(
      status: status ?? this.status,
      employee: employee ?? this.employee,
      today: today ?? this.today,
      recentAttendance: recentAttendance ?? this.recentAttendance,
      leaveBalance: leaveBalance ?? this.leaveBalance,
      isOffline: isOffline ?? this.isOffline,
      errorMessage: errorMessage,
    );
  }
}
