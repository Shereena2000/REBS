import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/network/api_exceptions.dart';
import '../domain/repository/dashboard_repository.dart';
import 'dashboard_state.dart';

class DashboardCubit extends Cubit<DashboardState> {
  final DashboardRepository _repository;

  DashboardCubit({DashboardRepository? repository})
      : _repository = repository ?? DashboardRepository(),
        super(const DashboardState());

  Future<void> loadDashboard() async {
    emit(state.copyWith(status: DashboardStatus.loading));
    try {
      final data = await _repository.fetchDashboard();
      // "No attendance yet" is shown as an empty recent-attendance list
      // inside the normal loaded dashboard, not as a separate full-page
      // state — the employee info and Check In button must stay reachable
      // even on a brand-new account with no history.
      emit(
        DashboardState(
          status: DashboardStatus.loaded,
          employee: data.employee,
          today: data.today,
          recentAttendance: data.recentAttendance,
          leaveBalance: data.leaveBalance,
          isOffline: data.isOffline,
        ),
      );
    } catch (e) {
      emit(state.copyWith(status: DashboardStatus.error, errorMessage: _messageFor(e)));
    }
  }

  String _messageFor(Object error) {
    if (error is ApiException) return error.message;
    return 'Something went wrong. Please try again.';
  }
}
