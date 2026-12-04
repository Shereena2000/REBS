import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/network/api_exceptions.dart';
import '../../../core/utils/company_time.dart';
import '../domain/repository/leave_repository.dart';
import 'leave_state.dart';

class LeaveCubit extends Cubit<LeaveState> {
  final LeaveRepository _repository;

  LeaveCubit({LeaveRepository? repository})
      : _repository = repository ?? LeaveRepository(),
        super(const LeaveState());

  Future<void> loadRequests() async {
    emit(state.copyWith(listStatus: LeaveListStatus.loading));
    try {
      final balance = await _repository.fetchBalance();
      final requests = await _repository.fetchRequests();
      emit(state.copyWith(listStatus: LeaveListStatus.loaded, requests: requests, leaveBalance: balance, isOffline: false));
    } catch (e) {
      emit(state.copyWith(listStatus: LeaveListStatus.error, listErrorMessage: _messageFor(e)));
    }
  }

  void selectLeaveType(String type) {
    emit(state.copyWith(selectedLeaveType: type, localValidationError: null, serverRejectionMessage: null));
  }

  void setStartDate(DateTime date) {
    emit(state.copyWith(startDate: date, localValidationError: null, serverRejectionMessage: null));
  }

  void setEndDate(DateTime date) {
    emit(state.copyWith(endDate: date, localValidationError: null, serverRejectionMessage: null));
  }

  void setReason(String reason) {
    emit(state.copyWith(reason: reason, localValidationError: null, serverRejectionMessage: null));
  }

  Future<void> submit() async {
    final validationError = _validate();
    if (validationError != null) {
      emit(state.copyWith(localValidationError: validationError, serverRejectionMessage: null));
      return;
    }

    emit(state.copyWith(isSubmitting: true, localValidationError: null, serverRejectionMessage: null));
    try {
      final created = await _repository.submit(
        leaveType: state.selectedLeaveType,
        startDate: state.startDate!,
        endDate: state.endDate!,
        reason: state.reason,
      );
      emit(
        state.copyWith(
          isSubmitting: false,
          requests: [created, ...state.requests],
          reason: '',
        ),
      );
    } on ApiException catch (e) {
      emit(state.copyWith(isSubmitting: false, serverRejectionMessage: e.message));
    }
  }

  /// Mirrors the rules the mock server re-checks independently — this is a
  /// UX convenience that avoids a pointless round-trip, not a replacement
  /// for server-side validation.
  String? _validate() {
    final start = state.startDate;
    final end = state.endDate;
    if (start == null || end == null) {
      return 'Please choose a start and end date.';
    }
    if (start.isBefore(CompanyTime.companyToday())) {
      return 'Start date cannot be before today.';
    }
    if (end.isBefore(start)) {
      return 'End date cannot be before the start date.';
    }
    final nonWhitespaceReason = state.reason.replaceAll(RegExp(r'\s'), '');
    if (nonWhitespaceReason.length < 10) {
      return 'Reason must contain at least 10 non-whitespace characters.';
    }
    final requestedDays = end.difference(start).inDays + 1;
    if (requestedDays > state.leaveBalance) {
      return 'Requested days ($requestedDays) exceed your available balance (${state.leaveBalance}).';
    }
    final overlaps = state.requests.any((r) {
      if (r.status != 'Pending' && r.status != 'Approved') return false;
      return !(end.isBefore(r.startDate) || start.isAfter(r.endDate));
    });
    if (overlaps) {
      return 'These dates overlap an existing pending or approved request.';
    }
    return null;
  }

  String _messageFor(Object error) {
    if (error is ApiException) return error.message;
    return 'Something went wrong. Please try again.';
  }
}
