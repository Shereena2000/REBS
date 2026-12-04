import 'package:uuid/uuid.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/storage/local_store.dart';
import '../../../dashboard/domain/model/today_attendance.dart';
import '../model/attendance_event.dart';

const _uuid = Uuid();

class AttendanceRepository {
  final ApiClient _apiClient;

  AttendanceRepository({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  /// Every outbox event, ordered by [AttendanceEvent.sequence] ascending so
  /// check-in is always processed before check-out for the same day.
  List<AttendanceEvent> getOutbox() {
    return LocalStore.getOutboxEvents().map(AttendanceEvent.fromStorageMap).toList();
  }

  /// Writes a new event to the outbox as `pending`. Called the instant the
  /// user taps the button — the clientEventId, timestamp and GPS fix are all
  /// captured here, before any network attempt, so a later sync never
  /// re-stamps "now".
  Future<AttendanceEvent> queueEvent({
    required AttendanceEventType type,
    required double latitude,
    required double longitude,
  }) async {
    final event = AttendanceEvent(
      clientEventId: _uuid.v4(),
      type: type,
      employeeId: AppConfig.employeeId,
      timestampUtc: DateTime.now().toUtc(),
      latitude: latitude,
      longitude: longitude,
      sequence: LocalStore.nextSequence(),
    );
    await LocalStore.putOutboxEvent(event.toStorageMap());
    return event;
  }

  /// Attempts to send one event to the server and persists whatever the
  /// outcome is. [clientEventId] is sent unchanged on every call for this
  /// event, so a resend after an unknown outcome (timeout/offline) is always
  /// safe: either the server never saw it before (processes it fresh) or it
  /// did (its idempotency map returns the original result) — either way this
  /// never creates a second record.
  Future<AttendanceEvent> submit(AttendanceEvent event) async {
    try {
      final response = await _apiClient.post('/attendance/events', event.toRequestJson());
      final resolved = (response['status'] as String?) == 'rejected'
          ? event.copyWith(syncStatus: AttendanceSyncStatus.rejected, rejectionReason: response['reason'] as String?)
          : event.copyWith(syncStatus: AttendanceSyncStatus.synced);
      await LocalStore.putOutboxEvent(resolved.toStorageMap());
      return resolved;
    } on ApiServerException catch (e) {
      // A 409 (attendance already exists) or 422 (e.g. outside geofence) is
      // a definitive business-rule rejection — the server has decided, so
      // it is not retried automatically.
      if (e.statusCode == 409 || e.statusCode == 422) {
        final resolved = event.copyWith(
          syncStatus: AttendanceSyncStatus.rejected,
          rejectionReason: e.message,
          retryCount: event.retryCount + 1,
        );
        await LocalStore.putOutboxEvent(resolved.toStorageMap());
        return resolved;
      }
      // Any other server error (e.g. a forced 500) is transient — stays
      // pending so the next sync attempt retries it.
      final resolved = event.copyWith(retryCount: event.retryCount + 1);
      await LocalStore.putOutboxEvent(resolved.toStorageMap());
      return resolved;
    } on ApiException {
      // Timeout or no connection: the server's outcome is unknown, so the
      // event stays pending — never marked rejected on an ambiguous result.
      final resolved = event.copyWith(retryCount: event.retryCount + 1);
      await LocalStore.putOutboxEvent(resolved.toStorageMap());
      return resolved;
    }
  }

  /// The current day's attendance summary, for the check-in page to decide
  /// whether the next valid action is check-in or check-out.
  Future<TodayAttendance> fetchTodayStatus() async {
    final monthKey = _monthKey(DateTime.now());
    final response = await _apiClient.get('/attendance', query: {'month': monthKey});
    return TodayAttendance.fromJson(response['today'] as Map<String, dynamic>);
  }

  static String _monthKey(DateTime date) => '${date.year}-${date.month.toString().padLeft(2, '0')}';
}
