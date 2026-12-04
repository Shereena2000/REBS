import '../../../../core/network/api_client.dart';
import '../../../../core/storage/local_store.dart';
import '../model/employee.dart';
import '../model/today_attendance.dart';

/// Everything the dashboard screen needs, bundled together after a
/// successful fetch (or recovered from cache when offline).
class DashboardData {
  final Employee employee;
  final TodayAttendance today;
  final List<AttendanceRecordSummary> recentAttendance;
  final int leaveBalance;
  final bool isOffline;

  const DashboardData({
    required this.employee,
    required this.today,
    required this.recentAttendance,
    required this.leaveBalance,
    required this.isOffline,
  });
}

/// Cache-first: always tries the network first (so data stays fresh), and
/// only falls back to the last cached response if that fails. If neither
/// the network nor the cache has anything, the failure is rethrown so the
/// cubit can show a real error state.
class DashboardRepository {
  final ApiClient _apiClient;

  DashboardRepository({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  static String _monthKey(DateTime date) => '${date.year}-${date.month.toString().padLeft(2, '0')}';

  Future<DashboardData> fetchDashboard() async {
    final monthKey = _monthKey(DateTime.now());
    final attendanceCacheKey = 'attendance_month_$monthKey';

    try {
      final employeeJson = await _apiClient.get('/employee/me');
      final attendanceJson = await _apiClient.get('/attendance', query: {'month': monthKey});
      final leaveJson = await _apiClient.get('/leave/balance');

      await LocalStore.putCache('employee', employeeJson);
      await LocalStore.putCache(attendanceCacheKey, attendanceJson);
      await LocalStore.putCache('leave_balance', leaveJson);

      return _toDashboardData(employeeJson, attendanceJson, leaveJson, isOffline: false);
    } catch (_) {
      final cachedEmployee = LocalStore.getCache('employee');
      final cachedAttendance = LocalStore.getCache(attendanceCacheKey);
      final cachedLeave = LocalStore.getCache('leave_balance');

      if (cachedEmployee == null || cachedAttendance == null || cachedLeave == null) {
        rethrow;
      }
      return _toDashboardData(cachedEmployee, cachedAttendance, cachedLeave, isOffline: true);
    }
  }

  DashboardData _toDashboardData(
    Map<String, dynamic> employeeJson,
    Map<String, dynamic> attendanceJson,
    Map<String, dynamic> leaveJson, {
    required bool isOffline,
  }) {
    final employee = Employee.fromJson(employeeJson['employee'] as Map<String, dynamic>);
    final today = TodayAttendance.fromJson(attendanceJson['today'] as Map<String, dynamic>);

    final records = (attendanceJson['records'] as List)
        .map((r) => AttendanceRecordSummary.fromJson(Map<String, dynamic>.from(r as Map)))
        .toList()
      ..sort((a, b) => b.timestampUtc.compareTo(a.timestampUtc));

    return DashboardData(
      employee: employee,
      today: today,
      recentAttendance: records.take(5).toList(),
      leaveBalance: leaveJson['balance'] as int,
      isOffline: isOffline,
    );
  }
}
