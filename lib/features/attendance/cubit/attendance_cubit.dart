import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/config/app_config.dart';
import '../../../core/connectivity/connectivity_service.dart';
import '../../../core/location/location_service.dart';
import '../../../core/sync/sync_engine.dart';
import '../../dashboard/domain/model/today_attendance.dart';
import '../domain/model/attendance_event.dart';
import '../domain/repository/attendance_repository.dart';
import 'attendance_state.dart';

class AttendanceCubit extends Cubit<AttendanceState> {
  final AttendanceRepository _repository;
  final LocationService _locationService;
  final SyncEngine _syncEngine;
  final ConnectivityService _connectivityService;
  StreamSubscription<bool>? _connectivitySubscription;

  AttendanceCubit({
    AttendanceRepository? repository,
    LocationService? locationService,
    SyncEngine? syncEngine,
    ConnectivityService? connectivityService,
  })  : _repository = repository ?? AttendanceRepository(),
        _locationService = locationService ?? LocationService(),
        _syncEngine = syncEngine ?? SyncEngine(),
        _connectivityService = connectivityService ?? ConnectivityService(),
        super(const AttendanceState()) {
    _connectivitySubscription = _connectivityService.onConnectivityChanged().listen(_onConnectivityChanged);
  }

  Future<void> initialize() async {
    emit(state.copyWith(status: AttendancePageStatus.loading));
    final isOnline = await _connectivityService.isOnline();

    AttendanceDayStatus todayStatus;
    try {
      final today = await _repository.fetchTodayStatus();
      todayStatus = today.status;
    } catch (_) {
      // Offline or server unreachable — fall back to what the local outbox implies.
      todayStatus = _deriveLocalStatus();
    }

    emit(
      state.copyWith(
        status: AttendancePageStatus.ready,
        todayStatus: todayStatus,
        pendingEvents: _unresolvedEvents(),
        isOnline: isOnline,
      ),
    );

    if (isOnline && _unresolvedEvents().any((e) => e.syncStatus == AttendanceSyncStatus.pending)) {
      await syncNow();
    }
  }

  Future<void> checkIn() => _submit(AttendanceEventType.checkIn);

  Future<void> checkOut() => _submit(AttendanceEventType.checkOut);

  Future<void> _submit(AttendanceEventType type) async {
    // Guards repeated taps: while a submission is in flight, further taps
    // are ignored outright, so they can never create a second local event.
    if (state.isSubmitting) return;
    if (type == AttendanceEventType.checkIn && state.todayStatus != AttendanceDayStatus.notCheckedIn) return;
    if (type == AttendanceEventType.checkOut && state.todayStatus != AttendanceDayStatus.checkedIn) return;

    emit(state.copyWith(isSubmitting: true, message: ''));

    final locationResult = await _locationService.getCurrentLocation();
    switch (locationResult) {
      case LocationSuccess(:final latitude, :final longitude):
        final distance = _locationService.distanceToOfficeMeters(latitude, longitude);
        if (distance > AppConfig.geofenceRadiusMeters) {
          emit(
            state.copyWith(
              isSubmitting: false,
              message:
                  "You're ${distance.round()}m from the office — check-in is only allowed within ${AppConfig.geofenceRadiusMeters.round()}m.",
            ),
          );
          return;
        }

        await _repository.queueEvent(type: type, latitude: latitude, longitude: longitude);
        emit(
          state.copyWith(
            todayStatus: type == AttendanceEventType.checkIn ? AttendanceDayStatus.checkedIn : AttendanceDayStatus.checkedOut,
            pendingEvents: _unresolvedEvents(),
            isSubmitting: false,
          ),
        );
        if (state.isOnline) await syncNow();
      case LocationPermissionDenied():
        emit(
          state.copyWith(
            isSubmitting: false,
            message: 'Location permission is required to check in. Please allow it and try again.',
          ),
        );
      case LocationPermissionDeniedForever():
        emit(
          state.copyWith(
            isSubmitting: false,
            message: 'Location permission was permanently denied. Enable it from the device Settings app.',
          ),
        );
      case LocationServiceDisabled():
        emit(
          state.copyWith(
            isSubmitting: false,
            message: 'Location services are turned off on this device. Please enable them and try again.',
          ),
        );
      case LocationUnavailable():
        emit(state.copyWith(isSubmitting: false, message: "Couldn't determine your location. Please try again."));
    }
  }

  Future<void> syncNow() async {
    if (state.isSyncing) return;
    emit(state.copyWith(isSyncing: true));

    final resolved = await _syncEngine.syncPendingEvents();
    final todayStatus = await _refreshedTodayStatus();

    emit(
      state.copyWith(
        isSyncing: false,
        pendingEvents: resolved.where((e) => e.syncStatus != AttendanceSyncStatus.synced).toList(),
        todayStatus: todayStatus,
      ),
    );
  }

  List<AttendanceEvent> _unresolvedEvents() {
    return _repository.getOutbox().where((e) => e.syncStatus != AttendanceSyncStatus.synced).toList();
  }

  AttendanceDayStatus _deriveLocalStatus() {
    final events = _repository.getOutbox().where((e) => e.syncStatus != AttendanceSyncStatus.rejected);
    final hasCheckOut = events.any((e) => e.type == AttendanceEventType.checkOut);
    final hasCheckIn = events.any((e) => e.type == AttendanceEventType.checkIn);
    if (hasCheckOut) return AttendanceDayStatus.checkedOut;
    if (hasCheckIn) return AttendanceDayStatus.checkedIn;
    return AttendanceDayStatus.notCheckedIn;
  }

  Future<AttendanceDayStatus> _refreshedTodayStatus() async {
    try {
      final today = await _repository.fetchTodayStatus();
      return today.status;
    } catch (_) {
      return _deriveLocalStatus();
    }
  }

  Future<void> _onConnectivityChanged(bool isOnline) async {
    emit(state.copyWith(isOnline: isOnline));
    if (isOnline && _unresolvedEvents().any((e) => e.syncStatus == AttendanceSyncStatus.pending)) {
      await syncNow();
    }
  }

  @override
  Future<void> close() {
    _connectivitySubscription?.cancel();
    return super.close();
  }
}
