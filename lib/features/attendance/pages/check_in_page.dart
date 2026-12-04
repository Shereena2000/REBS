import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/company_time.dart';
import '../../../core/widgets/app_bottom_nav_bar.dart';
import '../../../core/widgets/status_badge.dart';
import '../../dashboard/domain/model/today_attendance.dart';
import '../cubit/attendance_cubit.dart';
import '../cubit/attendance_state.dart';
import '../domain/model/attendance_event.dart';

class CheckInPage extends StatelessWidget {
  const CheckInPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => AttendanceCubit()..initialize(),
      child: Scaffold(
        appBar: AppBar(title: const Text('Check In')),
        body: BlocBuilder<AttendanceCubit, AttendanceState>(
          builder: (context, state) {
            if (state.status == AttendancePageStatus.loading) {
              return const Center(child: CircularProgressIndicator());
            }
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (!state.isOnline) const _OfflineBanner(),
                if (state.message != null && state.message!.isNotEmpty) _MessageBanner(message: state.message!),
                _StatusCard(todayStatus: state.todayStatus),
                const SizedBox(height: 20),
                _ActionButton(state: state),
                const SizedBox(height: 24),
                _PendingEventsSection(state: state),
              ],
            );
          },
        ),
        bottomNavigationBar: AppBottomNavBar(currentIndex: 0, onTap: (_) {}),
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
              'No internet connection. Your actions will be saved locally and synced when online.',
              style: TextStyle(color: AppColors.pending, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBanner extends StatelessWidget {
  final String message;

  const _MessageBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded, color: AppColors.error, size: 18),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: const TextStyle(color: AppColors.error, fontSize: 13))),
        ],
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  final AttendanceDayStatus todayStatus;

  const _StatusCard({required this.todayStatus});

  @override
  Widget build(BuildContext context) {
    final (icon, color, label) = switch (todayStatus) {
      AttendanceDayStatus.notCheckedIn => (Icons.location_on_rounded, AppColors.textSecondary, 'Not checked in yet'),
      AttendanceDayStatus.checkedIn => (Icons.check_circle_rounded, AppColors.success, 'Checked in today'),
      AttendanceDayStatus.checkedOut => (Icons.task_alt_rounded, AppColors.primary, "Today's attendance complete"),
    };

    return Column(
      children: [
        Container(
          width: 120,
          height: 120,
          decoration: const BoxDecoration(color: AppColors.surfaceLight, shape: BoxShape.circle),
          child: Icon(icon, color: color, size: 48),
        ),
        const SizedBox(height: 16),
        Text(label, style: Theme.of(context).textTheme.titleMedium),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  final AttendanceState state;

  const _ActionButton({required this.state});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<AttendanceCubit>();

    return switch (state.todayStatus) {
      AttendanceDayStatus.notCheckedIn => SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: state.isSubmitting ? null : cubit.checkIn,
            child: state.isSubmitting ? const _ButtonSpinner() : const Text('Check In'),
          ),
        ),
      AttendanceDayStatus.checkedIn => SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: state.isSubmitting ? null : cubit.checkOut,
            child: state.isSubmitting ? const _ButtonSpinner() : const Text('Check Out'),
          ),
        ),
      AttendanceDayStatus.checkedOut => Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14)),
          child: const Row(
            children: [
              Icon(Icons.check_circle_rounded, color: AppColors.success, size: 18),
              SizedBox(width: 10),
              Expanded(child: Text("You've already checked out today.")),
            ],
          ),
        ),
    };
  }
}

class _ButtonSpinner extends StatelessWidget {
  const _ButtonSpinner();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 20,
      width: 20,
      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
    );
  }
}

class _PendingEventsSection extends StatelessWidget {
  final AttendanceState state;

  const _PendingEventsSection({required this.state});

  @override
  Widget build(BuildContext context) {
    if (state.pendingEvents.isEmpty) return const SizedBox.shrink();

    final hasPending = state.pendingEvents.any((e) => e.syncStatus == AttendanceSyncStatus.pending);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.access_time_rounded, color: AppColors.pending, size: 18),
              const SizedBox(width: 8),
              Text('Pending Actions (${state.pendingEvents.length})'),
            ],
          ),
          const Divider(height: 24),
          for (final event in state.pendingEvents) _PendingEventTile(event: event),
          if (hasPending) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: state.isSyncing ? null : () => context.read<AttendanceCubit>().syncNow(),
                icon: state.isSyncing ? const _ButtonSpinner() : const Icon(Icons.refresh_rounded),
                label: Text(state.isSyncing ? 'Syncing...' : 'Sync Now'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PendingEventTile extends StatelessWidget {
  final AttendanceEvent event;

  const _PendingEventTile({required this.event});

  @override
  Widget build(BuildContext context) {
    final isPending = event.syncStatus == AttendanceSyncStatus.pending;
    final label = event.type == AttendanceEventType.checkIn ? 'Check-In' : 'Check-Out';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label),
                Text(
                  '${CompanyTime.formatDate(event.timestampUtc)} • ${CompanyTime.formatTime(event.timestampUtc)}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (!isPending && event.rejectionReason != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(event.rejectionReason!, style: const TextStyle(color: AppColors.error, fontSize: 12)),
                  ),
              ],
            ),
          ),
          StatusBadge(
            label: isPending ? 'Pending' : 'Rejected',
            color: isPending ? AppColors.pending : AppColors.error,
          ),
        ],
      ),
    );
  }
}
