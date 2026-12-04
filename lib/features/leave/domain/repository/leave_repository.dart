import '../../../../core/network/api_client.dart';
import '../../../../core/storage/local_store.dart';
import '../model/leave_request.dart';

/// Leave balance and the request list are cache-first, same pattern as the
/// dashboard, so they stay viewable offline. Submitting a new request has
/// no offline path at all — the assignment requires connectivity for that —
/// so [submit] simply lets a network failure propagate.
class LeaveRepository {
  final ApiClient _apiClient;

  LeaveRepository({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  Future<int> fetchBalance() async {
    try {
      final json = await _apiClient.get('/leave/balance');
      await LocalStore.putCache('leave_balance', json);
      return json['balance'] as int;
    } catch (_) {
      final cached = LocalStore.getCache('leave_balance');
      if (cached == null) rethrow;
      return cached['balance'] as int;
    }
  }

  Future<List<LeaveRequest>> fetchRequests() async {
    try {
      final json = await _apiClient.get('/leave/requests');
      await LocalStore.putCache('leave_requests', json);
      return _parse(json);
    } catch (_) {
      final cached = LocalStore.getCache('leave_requests');
      if (cached == null) rethrow;
      return _parse(cached);
    }
  }

  Future<LeaveRequest> submit({
    required String leaveType,
    required DateTime startDate,
    required DateTime endDate,
    required String reason,
  }) async {
    final response = await _apiClient.post('/leave/requests', {
      'leaveType': leaveType,
      'startDate': _dateOnly(startDate),
      'endDate': _dateOnly(endDate),
      'reason': reason,
    });
    return LeaveRequest.fromJson(response['request'] as Map<String, dynamic>);
  }

  List<LeaveRequest> _parse(Map<String, dynamic> json) {
    return (json['requests'] as List)
        .map((r) => LeaveRequest.fromJson(Map<String, dynamic>.from(r as Map)))
        .toList();
  }

  static String _dateOnly(DateTime date) => date.toIso8601String().substring(0, 10);
}
