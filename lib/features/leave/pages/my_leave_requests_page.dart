import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/company_time.dart';
import '../../../core/widgets/fade_slide_in.dart';
import '../../../core/widgets/status_badge.dart';
import '../cubit/leave_cubit.dart';
import '../cubit/leave_state.dart';
import '../domain/model/leave_request.dart';
import 'apply_leave_page.dart';

class MyLeaveRequestsPage extends StatelessWidget {
  const MyLeaveRequestsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Leave Requests'),
        actions: [
          IconButton(
            tooltip: 'Apply for leave',
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: const BoxDecoration(gradient: AppColors.primaryGradient, shape: BoxShape.circle),
              child: const Icon(Icons.add_rounded, color: Colors.white, size: 20),
            ),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => BlocProvider.value(
                    value: context.read<LeaveCubit>(),
                    child: const ApplyLeavePage(),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: BlocBuilder<LeaveCubit, LeaveState>(
        builder: (context, state) {
          switch (state.listStatus) {
            case LeaveListStatus.loading:
              return const Center(child: CircularProgressIndicator());
            case LeaveListStatus.error:
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.warning_rounded, color: AppColors.error, size: 56),
                      const SizedBox(height: 16),
                      Text(
                        state.listErrorMessage ?? 'Something went wrong.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: () => context.read<LeaveCubit>().loadRequests(),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              );
            case LeaveListStatus.loaded:
              if (state.requests.isEmpty) {
                return Center(
                  child: FadeSlideIn(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.beach_access_rounded, color: AppColors.primary, size: 44),
                        ),
                        const SizedBox(height: 16),
                        Text('No leave requests yet.', style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 4),
                        Text('Tap + to apply for leave.', style: Theme.of(context).textTheme.bodyMedium),
                      ],
                    ),
                  ),
                );
              }
              return Column(
                children: [
                  if (state.isOffline) const _OfflineBanner(),
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: state.requests.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) => FadeSlideIn(
                        delay: Duration(milliseconds: 70 * index.clamp(0, 8)),
                        child: _LeaveRequestCard(request: state.requests[index]),
                      ),
                    ),
                  ),
                ],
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
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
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
              "You're offline. Showing the last saved requests.",
              style: TextStyle(color: AppColors.pending, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _LeaveRequestCard extends StatelessWidget {
  final LeaveRequest request;

  const _LeaveRequestCard({required this.request});

  Color _statusColor(String status) {
    switch (status) {
      case 'Approved':
        return AppColors.success;
      case 'Rejected':
        return AppColors.error;
      default:
        return AppColors.pending;
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case 'Approved':
        return Icons.check_circle_rounded;
      case 'Rejected':
        return Icons.cancel_rounded;
      default:
        return Icons.hourglass_top_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(request.status);
    final dateRange =
        '${CompanyTime.formatCalendarDate(request.startDate)} - ${CompanyTime.formatCalendarDate(request.endDate)}';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppColors.card(radius: 18),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(_statusIcon(request.status), color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(dateRange, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(request.leaveType, style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
          StatusBadge(label: request.status, color: color),
        ],
      ),
    );
  }
}
