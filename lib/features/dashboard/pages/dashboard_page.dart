import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/fade_slide_in.dart';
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
                    FadeSlideIn(child: _EmployeeHeader(employee: state.employee!)),
                    const SizedBox(height: 20),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 120),
                      child: _TodayAttendanceCard(today: state.today!),
                    ),
                    const SizedBox(height: 16),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 240),
                      child: _StatsRow(today: state.today!, leaveBalance: state.leaveBalance ?? 0),
                    ),
                    const SizedBox(height: 24),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 360),
                      child: _RecentAttendanceSection(records: state.recentAttendance),
                    ),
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

  String get _initials {
    final parts = employee.name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  String get _greeting {
    final hour = CompanyTime.toCompanyLocal(DateTime.now().toUtc()).hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(3),
          decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.primaryGradient),
          child: CircleAvatar(
            radius: 26,
            backgroundColor: AppColors.surface,
            child: Text(
              _initials,
              style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800, fontSize: 16),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_greeting, style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 2),
              Text(employee.name, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 2),
              Text('${employee.id} • ${employee.department}', style: Theme.of(context).textTheme.bodyMedium),
            ],
          ),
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
    final statusColor = switch (today.status) {
      AttendanceDayStatus.notCheckedIn => AppColors.textSecondary,
      AttendanceDayStatus.checkedIn => AppColors.pending,
      AttendanceDayStatus.checkedOut => AppColors.success,
    };

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.navyGradient,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "TODAY'S ATTENDANCE",
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: statusColor.withValues(alpha: 0.2), shape: BoxShape.circle),
                child: Icon(
                  isCheckedIn ? Icons.check_rounded : Icons.schedule_rounded,
                  color: statusColor == AppColors.textSecondary ? Colors.white : statusColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      statusLabel,
                      style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
                    ),
                    if (today.checkInTime != null)
                      Text(
                        '${CompanyTime.formatTime(today.checkInTime!)} • ${CompanyTime.formatDate(today.checkInTime!)}',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 13),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.background,
              ),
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
      padding: const EdgeInsets.all(16),
      decoration: AppColors.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: AppColors.primary, size: 18),
          ),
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
        const SizedBox(height: 10),
        if (records.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text('No records yet.', style: Theme.of(context).textTheme.bodyMedium),
          )
        else
          Container(
            decoration: AppColors.card(),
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
