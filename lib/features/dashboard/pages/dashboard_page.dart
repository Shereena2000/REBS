import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/company_time.dart';
import '../../attendance/pages/check_in_page.dart';
import '../cubit/dashboard_cubit.dart';
import '../cubit/dashboard_state.dart';
import '../domain/model/employee.dart';
import '../domain/model/today_attendance.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text('REBS', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            Text('HRMS', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          ],
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: Icon(Icons.notifications_none_rounded),
          ),
        ],
      ),
      body: BlocBuilder<DashboardCubit, DashboardState>(
        builder: (context, state) {
          switch (state.status) {
            case DashboardStatus.loading:
              return const Center(child: CircularProgressIndicator());
            case DashboardStatus.error:
              return _ErrorView(message: state.errorMessage ?? 'Something went wrong.');
            case DashboardStatus.loaded:
              return RefreshIndicator(
                onRefresh: () => context.read<DashboardCubit>().loadDashboard(),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  children: [
                    if (state.isOffline) const _OfflineBanner(),
                    _EmployeeHeader(employee: state.employee!),
                    const SizedBox(height: 20),
                    _TodayAttendanceCard(today: state.today!),
                    const SizedBox(height: 16),
                    _StatsRow(today: state.today!, leaveBalance: state.leaveBalance ?? 0),
                    const SizedBox(height: 20),
                    _RecentAttendanceSection(records: state.recentAttendance),
                  ],
                ),
              );
          }
        },
      ),
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.pending.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(
        children: [
          Icon(Icons.wifi_off_rounded, color: AppColors.pending, size: 18),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              "You're offline. Showing the last saved data.",
              style: TextStyle(color: AppColors.pending, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;

  const _ErrorView({required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.warning_rounded, color: AppColors.error, size: 56),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () => context.read<DashboardCubit>().loadDashboard(),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmployeeHeader extends StatelessWidget {
  final Employee employee;

  const _EmployeeHeader({required this.employee});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const CircleAvatar(
          radius: 26,
          backgroundColor: AppColors.surfaceLight,
          child: Icon(Icons.person_rounded, color: AppColors.textSecondary),
        ),
        const SizedBox(width: 14),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(employee.name, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 2),
            Text('${employee.id} • ${employee.department}', style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
      ],
    );
  }
}

class _TodayAttendanceCard extends StatelessWidget {
  final TodayAttendance today;

  const _TodayAttendanceCard({required this.today});

  @override
  Widget build(BuildContext context) {
    final isCheckedIn = today.status != AttendanceDayStatus.notCheckedIn;
    final statusLabel = switch (today.status) {
      AttendanceDayStatus.checkedIn => 'Checked In',
      AttendanceDayStatus.checkedOut => 'Checked Out',
      AttendanceDayStatus.notCheckedIn => 'Not Checked In',
    };

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Today's Attendance", style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                isCheckedIn ? Icons.check_circle_rounded : Icons.cancel_rounded,
                color: isCheckedIn ? AppColors.success : AppColors.textSecondary,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                statusLabel,
                style: TextStyle(
                  color: isCheckedIn ? AppColors.success : AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              if (today.checkInTime != null)
                Text(
                  '${CompanyTime.formatTime(today.checkInTime!)} • ${CompanyTime.formatDate(today.checkInTime!)}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const CheckInPage()));
              },
              child: const Text('Go to Check In'),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  final TodayAttendance today;
  final int leaveBalance;

  const _StatsRow({required this.today, required this.leaveBalance});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _StatCard(
            icon: Icons.access_time_rounded,
            label: 'Working Duration',
            value: CompanyTime.formatDuration(today.workingDuration),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _StatCard(
            icon: Icons.event_available_rounded,
            label: 'Leave Balance',
            value: '$leaveBalance Days',
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _StatCard({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.textSecondary, size: 18),
          const SizedBox(height: 8),
          Text(value, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 2),
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}

class _RecentAttendanceSection extends StatelessWidget {
  final List<AttendanceRecordSummary> records;

  const _RecentAttendanceSection({required this.records});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Recent Attendance', style: Theme.of(context).textTheme.titleMedium),
        if (records.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text('No records yet.', style: Theme.of(context).textTheme.bodyMedium),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(children: records.map((r) => _AttendanceTile(record: r)).toList()),
          ),
      ],
    );
  }
}

class _AttendanceTile extends StatelessWidget {
  final AttendanceRecordSummary record;

  const _AttendanceTile({required this.record});

  @override
  Widget build(BuildContext context) {
    final isCheckIn = record.type == 'check_in';
    return ListTile(
      leading: Container(
        width: 10,
        height: 10,
        margin: const EdgeInsets.only(top: 4),
        decoration: BoxDecoration(
          color: isCheckIn ? AppColors.success : AppColors.primary,
          shape: BoxShape.circle,
        ),
      ),
      title: Text(CompanyTime.formatDate(record.timestampUtc)),
      subtitle: Text('${isCheckIn ? 'Checked In' : 'Checked Out'} • ${CompanyTime.formatTime(record.timestampUtc)}'),
    );
  }
}
