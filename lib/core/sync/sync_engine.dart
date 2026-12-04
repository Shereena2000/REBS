import '../../features/attendance/domain/model/attendance_event.dart';
import '../../features/attendance/domain/repository/attendance_repository.dart';

/// Drains the attendance outbox: sends every `pending` event to the server,
/// one at a time, oldest [AttendanceEvent.sequence] first — awaiting each
/// result before sending the next. This serial order is what guarantees
/// check-in is always attempted (and resolved) before check-out for the
/// same day; if an event's outcome stays unknown (timeout/offline), the
/// drain stops rather than risk sending a check-out ahead of an
/// unresolved check-in.
///
/// Plain Dart, no Flutter imports, so it can be unit-tested directly.
class SyncEngine {
  final AttendanceRepository _repository;

  SyncEngine({AttendanceRepository? repository}) : _repository = repository ?? AttendanceRepository();

  Future<List<AttendanceEvent>> syncPendingEvents() async {
    final pending = _repository.getOutbox().where((e) => e.syncStatus == AttendanceSyncStatus.pending).toList()
      ..sort((a, b) => a.sequence.compareTo(b.sequence));

    for (final event in pending) {
      final resolved = await _repository.submit(event);
      if (resolved.syncStatus == AttendanceSyncStatus.pending) {
        // Outcome unknown (timeout/offline) — stop here to preserve ordering.
        break;
      }
    }

    return _repository.getOutbox();
  }
}
