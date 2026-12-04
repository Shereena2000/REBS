// A stand-in for the real REBS backend, used only for development and the
// demo recording. Run it with:
//
//   dart run bin/mock_server.dart
//
// It listens on http://localhost:8080 (Android emulator reaches it at
// 10.0.2.2:8080, which is what the app is configured to call — see
// lib/core/config/app_config.dart). Everything lives in memory and resets
// whenever you restart this process; that's intentional, it's a test
// double, not a real database.
//
// Every route accepts an optional `?scenario=` query parameter to force a
// specific situation on demand, for the demo video and manual testing:
//   - (absent) / success  -> normal fast response
//   - slow                -> ~3s delay before responding normally
//   - timeout             -> ~6s delay (longer than the app's 5s client
//                            timeout) before still writing the record and
//                            responding — this reproduces "server accepted
//                            it, but the client already gave up waiting".
//   - error               -> immediate 500, nothing is written
//
// Two business-rule rejection paths need no query param, because they are
// exactly the real rules a production server would enforce:
//   - POST /attendance/events: re-submitting a check-in for a day that
//     already has one (a *different* clientEventId) -> 409.
//   - POST /leave/requests: a reason containing the literal text
//     "FORCE_REJECT" is treated as failing server-side validation -> 422,
//     to make the "server rejects what local validation allowed" case
//     reproducible without needing to fake a real overlap/balance bug.
// shelf/shelf_router are declared under dev_dependencies — this script is a
// dev-only tool (bin/) never bundled into the app, so that's intentional.
// ignore_for_file: depend_on_referenced_packages
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_router/shelf_router.dart';

// ---- Configuration (mirrors lib/core/config/app_config.dart) ----

const double officeLatitude = 12.9716;
const double officeLongitude = 77.5946;
const double geofenceRadiusMeters = 200;
const int companyUtcOffsetMinutes = 5 * 60 + 30; // Asia/Kolkata

// ---- In-memory state ----

final _employee = {
  'id': 'EMP-1001',
  'name': 'Shereena J',
  'department': 'Marketing',
};

final _office = {
  'latitude': officeLatitude,
  'longitude': officeLongitude,
  'radiusMeters': geofenceRadiusMeters,
  'timezoneOffsetMinutes': companyUtcOffsetMinutes,
};

/// Every attendance event ever accepted, in submission order.
/// Each entry: {clientEventId, type, employeeId, timestampUtc, latitude, longitude}
final List<Map<String, dynamic>> _attendanceEvents = [];

/// clientEventId -> the response body we sent the first time we processed it.
/// Replaying the same id returns this instead of creating a new record.
final Map<String, Map<String, dynamic>> _processedEvents = {};

int _leaveBalance = 12;
int _nextLeaveId = 1;

/// Seeded so the "My Leave Requests" screen has something to show on first run.
final List<Map<String, dynamic>> _leaveRequests = [
  {
    'id': 'seed-1',
    'leaveType': 'Sick Leave',
    'startDate': '2026-11-01',
    'endDate': '2026-11-02',
    'reason': 'Fever and rest',
    'status': 'Approved',
  },
  {
    'id': 'seed-2',
    'leaveType': 'Casual Leave',
    'startDate': '2026-10-15',
    'endDate': '2026-10-16',
    'reason': 'Family function',
    'status': 'Rejected',
  },
];

void main() async {
  final router = Router();

  router.get('/employee/me', _handleGetEmployee);
  router.get('/attendance', _handleGetAttendance);
  router.post('/attendance/events', _handlePostAttendanceEvent);
  router.get('/leave/balance', _handleGetLeaveBalance);
  router.get('/leave/requests', _handleGetLeaveRequests);
  router.post('/leave/requests', _handlePostLeaveRequest);

  final handler = const Pipeline().addMiddleware(logRequests()).addHandler(router.call);

  final server = await shelf_io.serve(handler, InternetAddress.anyIPv4, 8080);
  // ignore: avoid_print
  print('REBS mock server listening on http://${server.address.host}:${server.port}');
}

// ---- Handlers ----

Future<Response> _handleGetEmployee(Request request) async {
  await _applyScenarioDelay(request);
  if (_forcedError(request)) return _serverError();

  return _json({'employee': _employee, 'office': _office});
}

Future<Response> _handleGetAttendance(Request request) async {
  await _applyScenarioDelay(request);
  if (_forcedError(request)) return _serverError();

  final month = request.url.queryParameters['month']; // YYYY-MM
  final records = month == null
      ? _attendanceEvents
      : _attendanceEvents.where((e) => (e['timestampUtc'] as String).startsWith(month)).toList();

  return _json({'records': records, 'today': _todaySummary()});
}

Future<Response> _handlePostAttendanceEvent(Request request) async {
  await _applyScenarioDelay(request);
  if (_forcedError(request)) return _serverError();

  final body = jsonDecode(await request.readAsString()) as Map<String, dynamic>;
  final clientEventId = body['clientEventId'] as String?;
  if (clientEventId == null) {
    return _validationError('clientEventId', 'clientEventId is required.');
  }

  // Idempotent replay: we've already resolved this exact event before.
  final previous = _processedEvents[clientEventId];
  if (previous != null) {
    return _json(previous, status: 200);
  }

  final type = body['type'] as String?; // 'check_in' | 'check_out'
  final latitude = (body['latitude'] as num?)?.toDouble();
  final longitude = (body['longitude'] as num?)?.toDouble();
  final timestampUtc = body['timestampUtc'] as String?;

  if (type == null || latitude == null || longitude == null || timestampUtc == null) {
    return _validationError('event', 'type, latitude, longitude and timestampUtc are required.');
  }

  // Server-side geofence re-check — the client's own check is UX only.
  final distance = _distanceMeters(latitude, longitude, officeLatitude, officeLongitude);
  if (distance > geofenceRadiusMeters) {
    final result = {
      'status': 'rejected',
      'reason': 'Outside the permitted office area (${distance.round()}m away).',
    };
    return _json(result, status: 422);
  }

  final day = timestampUtc.substring(0, 10); // YYYY-MM-DD
  final todaysEvents = _attendanceEvents.where((e) => (e['timestampUtc'] as String).startsWith(day));
  final hasCheckIn = todaysEvents.any((e) => e['type'] == 'check_in');
  final hasCheckOut = todaysEvents.any((e) => e['type'] == 'check_out');

  if (type == 'check_in' && hasCheckIn) {
    final result = {'status': 'rejected', 'reason': 'Attendance already exists for today.'};
    _processedEvents[clientEventId] = result;
    return _json(result, status: 409);
  }
  if (type == 'check_out' && !hasCheckIn) {
    final result = {'status': 'rejected', 'reason': 'Check-out requires a check-in first.'};
    _processedEvents[clientEventId] = result;
    return _json(result, status: 409);
  }
  if (type == 'check_out' && hasCheckOut) {
    final result = {'status': 'rejected', 'reason': 'Attendance already exists for today.'};
    _processedEvents[clientEventId] = result;
    return _json(result, status: 409);
  }

  final event = {
    'clientEventId': clientEventId,
    'type': type,
    'employeeId': body['employeeId'],
    'timestampUtc': timestampUtc,
    'latitude': latitude,
    'longitude': longitude,
  };
  _attendanceEvents.add(event);

  final result = {'status': 'synced', 'event': event};
  _processedEvents[clientEventId] = result;
  return _json(result, status: 200);
}

Future<Response> _handleGetLeaveBalance(Request request) async {
  await _applyScenarioDelay(request);
  if (_forcedError(request)) return _serverError();

  return _json({'balance': _leaveBalance});
}

Future<Response> _handleGetLeaveRequests(Request request) async {
  await _applyScenarioDelay(request);
  if (_forcedError(request)) return _serverError();

  return _json({'requests': _leaveRequests});
}

Future<Response> _handlePostLeaveRequest(Request request) async {
  await _applyScenarioDelay(request);
  if (_forcedError(request)) return _serverError();

  final body = jsonDecode(await request.readAsString()) as Map<String, dynamic>;
  final leaveType = body['leaveType'] as String?;
  final startDate = body['startDate'] as String?; // YYYY-MM-DD
  final endDate = body['endDate'] as String?;
  final reason = body['reason'] as String?;

  if (leaveType == null || startDate == null || endDate == null || reason == null) {
    return _validationError('request', 'leaveType, startDate, endDate and reason are required.');
  }

  final start = DateTime.parse(startDate);
  final end = DateTime.parse(endDate);
  final today = _companyToday();

  if (start.isBefore(today)) {
    return _validationError('startDate', 'Start date cannot be before today.');
  }
  if (end.isBefore(start)) {
    return _validationError('endDate', 'End date cannot be before start date.');
  }
  final nonWhitespaceReason = reason.replaceAll(RegExp(r'\s'), '');
  if (nonWhitespaceReason.length < 10) {
    return _validationError('reason', 'Reason must contain at least 10 non-whitespace characters.');
  }
  if (reason.contains('FORCE_REJECT')) {
    return _validationError('reason', 'Rejected by server-side policy check.');
  }

  final requestedDays = end.difference(start).inDays + 1;
  if (requestedDays > _leaveBalance) {
    return _validationError('requestedDays', 'Requested days exceed available balance.');
  }

  final overlaps = _leaveRequests.any((r) {
    if (r['status'] != 'Pending' && r['status'] != 'Approved') return false;
    final rStart = DateTime.parse(r['startDate'] as String);
    final rEnd = DateTime.parse(r['endDate'] as String);
    return !(end.isBefore(rStart) || start.isAfter(rEnd));
  });
  if (overlaps) {
    return _validationError('dates', 'These dates overlap an existing pending or approved request.');
  }

  final created = {
    'id': 'req-${_nextLeaveId++}',
    'leaveType': leaveType,
    'startDate': startDate,
    'endDate': endDate,
    'reason': reason,
    'status': 'Pending',
  };
  _leaveRequests.insert(0, created);

  return _json({'request': created}, status: 201);
}

// ---- Helpers ----

Map<String, dynamic> _todaySummary() {
  final day = _companyToday().toIso8601String().substring(0, 10);
  final todaysEvents = _attendanceEvents.where((e) => (e['timestampUtc'] as String).startsWith(day)).toList();
  final checkIn = todaysEvents.where((e) => e['type'] == 'check_in').cast<Map<String, dynamic>?>().firstOrNullWhere();
  final checkOut = todaysEvents.where((e) => e['type'] == 'check_out').cast<Map<String, dynamic>?>().firstOrNullWhere();

  return {
    'status': checkOut != null ? 'Checked Out' : (checkIn != null ? 'Checked In' : 'Not Checked In'),
    'checkInTime': checkIn?['timestampUtc'],
    'checkOutTime': checkOut?['timestampUtc'],
  };
}

DateTime _companyToday() {
  final now = DateTime.now().toUtc().add(Duration(minutes: companyUtcOffsetMinutes));
  return DateTime.utc(now.year, now.month, now.day);
}

double _distanceMeters(double lat1, double lon1, double lat2, double lon2) {
  const earthRadius = 6371000.0;
  final dLat = _degToRad(lat2 - lat1);
  final dLon = _degToRad(lon2 - lon1);
  final a = sin(dLat / 2) * sin(dLat / 2) +
      cos(_degToRad(lat1)) * cos(_degToRad(lat2)) * sin(dLon / 2) * sin(dLon / 2);
  final c = 2 * atan2(sqrt(a), sqrt(1 - a));
  return earthRadius * c;
}

double _degToRad(double deg) => deg * (pi / 180);

Future<void> _applyScenarioDelay(Request request) async {
  final scenario = request.url.queryParameters['scenario'];
  switch (scenario) {
    case 'slow':
      await Future.delayed(const Duration(seconds: 3));
      break;
    case 'timeout':
      await Future.delayed(const Duration(seconds: 6));
      break;
    default:
      break;
  }
}

bool _forcedError(Request request) => request.url.queryParameters['scenario'] == 'error';

Response _serverError() {
  return _json({'message': 'Internal server error (forced by ?scenario=error).'}, status: 500);
}

Response _validationError(String field, String reason) {
  return _json({'field': field, 'reason': reason}, status: 422);
}

Response _json(Map<String, dynamic> body, {int status = 200}) {
  return Response(status, body: jsonEncode(body), headers: {'content-type': 'application/json'});
}

extension<T> on Iterable<T> {
  T? firstOrNullWhere() => isEmpty ? null : first;
}
