import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/company_time.dart';
import '../../../core/widgets/fade_slide_in.dart';
import '../cubit/leave_cubit.dart';
import '../cubit/leave_state.dart';

class ApplyLeavePage extends StatefulWidget {
  const ApplyLeavePage({super.key});

  @override
  State<ApplyLeavePage> createState() => _ApplyLeavePageState();
}

class _ApplyLeavePageState extends State<ApplyLeavePage> {
  late final TextEditingController _reasonController;

  @override
  void initState() {
    super.initState();
    _reasonController = TextEditingController(
      text: context.read<LeaveCubit>().state.reason,
    );
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Apply for Leave')),
      body: BlocConsumer<LeaveCubit, LeaveState>(
        listenWhen: (previous, current) =>
            previous.isSubmitting && !current.isSubmitting,
        listener: (context, state) {
          final succeeded =
              state.localValidationError == null &&
              state.serverRejectionMessage == null;
          if (succeeded) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Leave request submitted.')),
            );
            Navigator.pop(context);
          }
        },
        builder: (context, state) {
          final cubit = context.read<LeaveCubit>();
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: FadeSlideIn(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _LeaveTypeSelector(selected: state.selectedLeaveType),
                  const SizedBox(height: 20),
                  const _FieldLabel('Start Date'),
                  const SizedBox(height: 8),
                  _DateField(
                    date: state.startDate,
                    onTap: () => _pickDate(
                      context,
                      initial: state.startDate ?? CompanyTime.companyToday(),
                      firstDate: CompanyTime.companyToday(),
                      onPicked: cubit.setStartDate,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const _FieldLabel('End Date'),
                  const SizedBox(height: 8),
                  _DateField(
                    date: state.endDate,
                    onTap: () => _pickDate(
                      context,
                      initial:
                          state.endDate ??
                          state.startDate ??
                          CompanyTime.companyToday(),
                      firstDate: state.startDate ?? CompanyTime.companyToday(),
                      onPicked: cubit.setEndDate,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const _FieldLabel('Reason'),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _reasonController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      hintText: 'Describe the reason for your leave',
                    ),
                    onChanged: cubit.setReason,
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: AppColors.card(radius: 16),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.event_available_rounded,
                          color: AppColors.success,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Requested Days: ${state.requestedDays}\nAvailable Balance: ${state.leaveBalance} Days',
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (state.localValidationError != null) ...[
                    const SizedBox(height: 12),
                    _FeedbackBanner(
                      message: state.localValidationError!,
                      isServerRejection: false,
                    ),
                  ],
                  if (state.serverRejectionMessage != null) ...[
                    const SizedBox(height: 12),
                    _FeedbackBanner(
                      message: state.serverRejectionMessage!,
                      isServerRejection: true,
                    ),
                  ],
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: state.isSubmitting ? null : cubit.submit,
                      child: state.isSubmitting
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Submit Request'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _pickDate(
    BuildContext context, {
    required DateTime initial,
    required DateTime firstDate,
    required ValueChanged<DateTime> onPicked,
  }) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(firstDate) ? firstDate : initial,
      firstDate: firstDate,
      lastDate: firstDate.add(const Duration(days: 365)),
    );
    if (picked != null) onPicked(picked);
  }
}

class _FeedbackBanner extends StatelessWidget {
  final String message;
  final bool isServerRejection;

  const _FeedbackBanner({
    required this.message,
    required this.isServerRejection,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: AppColors.error,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isServerRejection
                      ? 'Rejected by server'
                      : 'Fix this before submitting',
                  style: const TextStyle(
                    color: AppColors.error,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
                Text(
                  message,
                  style: const TextStyle(color: AppColors.error, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LeaveTypeSelector extends StatelessWidget {
  final String selected;

  const _LeaveTypeSelector({required this.selected});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _TypeChip(
            label: 'Casual Leave',
            selected: selected == 'Casual Leave',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _TypeChip(
            label: 'Sick Leave',
            selected: selected == 'Sick Leave',
          ),
        ),
      ],
    );
  }
}

class _TypeChip extends StatelessWidget {
  final String label;
  final bool selected;

  const _TypeChip({required this.label, required this.selected});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => context.read<LeaveCubit>().selectLeaveType(label),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(vertical: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: selected ? AppColors.primaryGradient : null,
          color: selected ? null : AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Colors.white.withValues(alpha: selected ? 0 : 0.06),
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.4),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  final DateTime? date;
  final VoidCallback onTap;

  const _DateField({required this.date, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.calendar_today_rounded,
              size: 18,
              color: AppColors.primary,
            ),
            const SizedBox(width: 10),
            Text(
              date != null
                  ? CompanyTime.formatCalendarDate(date!)
                  : 'Select a date',
            ),
          ],
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String text;

  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AppColors.textSecondary,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
