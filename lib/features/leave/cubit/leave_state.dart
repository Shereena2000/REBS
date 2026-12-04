import '../domain/model/leave_request.dart';

enum LeaveListStatus { loading, loaded, error }

class LeaveState {
  final LeaveListStatus listStatus;
  final List<LeaveRequest> requests;
  final int leaveBalance;
  final bool isOffline;
  final String? listErrorMessage;

  // Apply-for-leave form fields.
  final String selectedLeaveType;
  final DateTime? startDate;
  final DateTime? endDate;
  final String reason;
  final bool isSubmitting;

  /// A problem the device itself caught before even calling the server —
  /// shown as "fix this before submitting".
  final String? localValidationError;

  /// A rejection the server returned even though local validation passed —
  /// shown distinctly, since the device genuinely couldn't have known.
  final String? serverRejectionMessage;

  const LeaveState({
    this.listStatus = LeaveListStatus.loading,
    this.requests = const [],
    this.leaveBalance = 0,
    this.isOffline = false,
    this.listErrorMessage,
    this.selectedLeaveType = 'Casual Leave',
    this.startDate,
    this.endDate,
    this.reason = '',
    this.isSubmitting = false,
    this.localValidationError,
    this.serverRejectionMessage,
  });

  LeaveState copyWith({
    LeaveListStatus? listStatus,
    List<LeaveRequest>? requests,
    int? leaveBalance,
    bool? isOffline,
    String? listErrorMessage,
    String? selectedLeaveType,
    DateTime? startDate,
    DateTime? endDate,
    String? reason,
    bool? isSubmitting,
    String? localValidationError,
    String? serverRejectionMessage,
  }) {
    return LeaveState(
      listStatus: listStatus ?? this.listStatus,
      requests: requests ?? this.requests,
      leaveBalance: leaveBalance ?? this.leaveBalance,
      isOffline: isOffline ?? this.isOffline,
      listErrorMessage: listErrorMessage,
      selectedLeaveType: selectedLeaveType ?? this.selectedLeaveType,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      reason: reason ?? this.reason,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      localValidationError: localValidationError,
      serverRejectionMessage: serverRejectionMessage,
    );
  }

  int get requestedDays {
    if (startDate == null || endDate == null) return 0;
    return endDate!.difference(startDate!).inDays + 1;
  }
}
