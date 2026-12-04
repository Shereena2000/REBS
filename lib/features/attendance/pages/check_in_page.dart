import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../../core/config/app_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/company_time.dart';
import '../../../core/widgets/app_bottom_nav_bar.dart';
import '../../../core/widgets/fade_slide_in.dart';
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
      child: BlocBuilder<AttendanceCubit, AttendanceState>(
        builder: (context, state) {
          final accent = _accentFor(state.todayStatus);
          return Scaffold(
            extendBodyBehindAppBar: true,
            appBar: AppBar(title: const Text('Check In')),
            body: Stack(
              children: [
                Container(decoration: const BoxDecoration(gradient: AppColors.backgroundGradient)),
                // A soft glow at the top that cross-fades to the status colour.
                Positioned(
                  top: -140,
                  left: -60,
                  right: -60,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 700),
                    height: 420,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: [accent.withValues(alpha: 0.28), accent.withValues(alpha: 0)]),
                    ),
                  ),
                ),
                SafeArea(
                  child: state.status == AttendancePageStatus.loading
                      ? const Center(child: CircularProgressIndicator())
                      : _CheckInBody(state: state),
                ),
              ],
            ),
            bottomNavigationBar: AppBottomNavBar(currentIndex: 0, onTap: (_) {}),
          );
        },
      ),
    );
  }
}

Color _accentFor(AttendanceDayStatus status) => switch (status) {
      AttendanceDayStatus.notCheckedIn => AppColors.primary,
      AttendanceDayStatus.checkedIn => AppColors.pending,
      AttendanceDayStatus.checkedOut => AppColors.success,
    };

LinearGradient _gradientFor(AttendanceDayStatus status) => switch (status) {
      AttendanceDayStatus.notCheckedIn => AppColors.primaryGradient,
      AttendanceDayStatus.checkedIn => AppColors.warningGradient,
      AttendanceDayStatus.checkedOut => AppColors.successGradient,
    };

class _CheckInBody extends StatelessWidget {
  final AttendanceState state;

  const _CheckInBody({required this.state});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 56, 20, 24),
      children: [
        if (!state.isOnline) const FadeSlideIn(child: _OfflineBanner()),
        if (state.message != null && state.message!.isNotEmpty)
          FadeSlideIn(key: ValueKey(state.message), offsetY: -12, child: _MessageBanner(message: state.message!)),
        const FadeSlideIn(child: _LiveClock()),
        const SizedBox(height: 8),
        FadeSlideIn(
          delay: const Duration(milliseconds: 100),
          child: Center(
            child: _InfoChip(
              icon: Icons.location_on_rounded,
              label: 'Office zone • ${AppConfig.geofenceRadiusMeters.round()} m radius',
            ),
          ),
        ),
        const SizedBox(height: 12),
        FadeSlideIn(
          delay: const Duration(milliseconds: 200),
          offsetY: 40,
          child: Center(child: _CheckButton(state: state)),
        ),
        const SizedBox(height: 12),
        FadeSlideIn(delay: const Duration(milliseconds: 320), child: _StatusText(status: state.todayStatus)),
        const SizedBox(height: 28),
        FadeSlideIn(delay: const Duration(milliseconds: 420), child: _PendingEventsSection(state: state)),
      ],
    );
  }
}

class _LiveClock extends StatefulWidget {
  const _LiveClock();

  @override
  State<_LiveClock> createState() => _LiveClockState();
}

class _LiveClockState extends State<_LiveClock> {
  late DateTime _now;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now().toUtc();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now().toUtc());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final local = CompanyTime.toCompanyLocal(_now);
    return Column(
      children: [
        Text(
          DateFormat('hh:mm:ss a').format(local),
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 42,
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 4),
        Text(DateFormat('EEEE, dd MMM yyyy').format(local), style: Theme.of(context).textTheme.bodyMedium),
      ],
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.textSecondary),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
        ],
      ),
    );
  }
}

/// The hero action: a large gradient button ringed by expanding pulse waves.
/// Tapping springs it down; a successful status change fires a one-shot
/// burst ring and swaps the icon with a scale transition.
class _CheckButton extends StatefulWidget {
  final AttendanceState state;

  const _CheckButton({required this.state});

  @override
  State<_CheckButton> createState() => _CheckButtonState();
}

class _CheckButtonState extends State<_CheckButton> with TickerProviderStateMixin {
  static const _canvas = 300.0;
  static const _button = 188.0;

  late final AnimationController _pulse;
  late final AnimationController _burst;
  bool _pressed = false;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800));
    _burst = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.of(context).disableAnimations;
    _syncPulse();
  }

  @override
  void didUpdateWidget(covariant _CheckButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state.todayStatus != widget.state.todayStatus) {
      if (!_reduceMotion) _burst.forward(from: 0);
      HapticFeedback.mediumImpact();
    }
    _syncPulse();
  }

  void _syncPulse() {
    final shouldPulse = !_reduceMotion && widget.state.todayStatus != AttendanceDayStatus.checkedOut;
    if (shouldPulse && !_pulse.isAnimating) {
      _pulse.repeat();
    } else if (!shouldPulse && _pulse.isAnimating) {
      _pulse.stop();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    _burst.dispose();
    super.dispose();
  }

  void _onTap() {
    final cubit = context.read<AttendanceCubit>();
    switch (widget.state.todayStatus) {
      case AttendanceDayStatus.notCheckedIn:
        cubit.checkIn();
      case AttendanceDayStatus.checkedIn:
        cubit.checkOut();
      case AttendanceDayStatus.checkedOut:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.state.todayStatus;
    final submitting = widget.state.isSubmitting;
    final actionable = status != AttendanceDayStatus.checkedOut && !submitting;
    final accent = _accentFor(status);

    final (icon, label) = switch (status) {
      AttendanceDayStatus.notCheckedIn => (Icons.fingerprint_rounded, 'CHECK IN'),
      AttendanceDayStatus.checkedIn => (Icons.logout_rounded, 'CHECK OUT'),
      AttendanceDayStatus.checkedOut => (Icons.check_rounded, 'ALL DONE'),
    };

    return SizedBox(
      width: _canvas,
      height: _canvas,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _RingsPainter(
                  pulse: _pulse,
                  burst: _burst,
                  pulseColor: accent,
                  burstColor: AppColors.success,
                  innerRadius: _button / 2,
                  outerRadius: _canvas / 2,
                ),
              ),
            ),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: actionable ? (_) => setState(() => _pressed = true) : null,
            onTapCancel: () => setState(() => _pressed = false),
            onTapUp: (_) => setState(() => _pressed = false),
            onTap: actionable
                ? () {
                    HapticFeedback.lightImpact();
                    _onTap();
                  }
                : null,
            child: AnimatedScale(
              scale: _pressed ? 0.92 : 1,
              duration: const Duration(milliseconds: 140),
              curve: Curves.easeOut,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 600),
                curve: Curves.easeInOut,
                width: _button,
                height: _button,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: _gradientFor(status),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.25), width: 3),
                  boxShadow: [
                    BoxShadow(color: accent.withValues(alpha: 0.5), blurRadius: 36, offset: const Offset(0, 14)),
                  ],
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 350),
                  switchInCurve: Curves.easeOutBack,
                  transitionBuilder: (child, animation) => ScaleTransition(
                    scale: animation,
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                  child: submitting
                      ? const SizedBox(
                          key: ValueKey('submitting'),
                          width: 44,
                          height: 44,
                          child: CircularProgressIndicator(strokeWidth: 3.5, color: Colors.white),
                        )
                      : Column(
                          key: ValueKey(status),
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(icon, color: Colors.white, size: 62),
                            const SizedBox(height: 6),
                            Text(
                              label,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 2,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RingsPainter extends CustomPainter {
  final Animation<double> pulse;
  final Animation<double> burst;
  final Color pulseColor;
  final Color burstColor;
  final double innerRadius;
  final double outerRadius;

  _RingsPainter({
    required this.pulse,
    required this.burst,
    required this.pulseColor,
    required this.burstColor,
    required this.innerRadius,
    required this.outerRadius,
  }) : super(repaint: Listenable.merge([pulse, burst]));

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);

    if (pulse.isAnimating) {
      for (var i = 0; i < 3; i++) {
        final p = (pulse.value + i / 3) % 1;
        final radius = innerRadius + (outerRadius - innerRadius) * Curves.easeOut.transform(p);
        final paint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = pulseColor.withValues(alpha: (1 - p) * 0.4);
        canvas.drawCircle(center, radius, paint);
      }
    }

    if (burst.isAnimating) {
      final t = Curves.easeOutCubic.transform(burst.value);
      final radius = innerRadius + (outerRadius * 1.05 - innerRadius) * t;
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8 * (1 - t) + 1
          ..color = burstColor.withValues(alpha: (1 - t) * 0.8),
      );
      // Sparkle dots flying outwards.
      for (var i = 0; i < 10; i++) {
        final angle = i / 10 * 2 * math.pi;
        final dist = innerRadius + (outerRadius - innerRadius) * 1.1 * t;
        canvas.drawCircle(
          center + Offset(math.cos(angle), math.sin(angle)) * dist,
          3.5 * (1 - t) + 0.5,
          Paint()..color = burstColor.withValues(alpha: (1 - t)),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RingsPainter old) =>
      old.pulseColor != pulseColor || old.burstColor != burstColor || old.innerRadius != innerRadius;
}

class _StatusText extends StatelessWidget {
  final AttendanceDayStatus status;

  const _StatusText({required this.status});

  @override
  Widget build(BuildContext context) {
    final (title, subtitle) = switch (status) {
      AttendanceDayStatus.notCheckedIn => ('Ready to start your day?', 'Tap the button when you are at the office.'),
      AttendanceDayStatus.checkedIn => ("You're checked in", 'Tap the button when you are done for the day.'),
      AttendanceDayStatus.checkedOut => ("Today's attendance complete", "You've already checked out today."),
    };

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.25), end: Offset.zero).animate(animation),
          child: child,
        ),
      ),
      child: Column(
        key: ValueKey(status),
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 18)),
          const SizedBox(height: 6),
          Text(subtitle, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
        ],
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
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.pending.withValues(alpha: 0.3)),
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
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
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

class _PendingEventsSection extends StatelessWidget {
  final AttendanceState state;

  const _PendingEventsSection({required this.state});

  @override
  Widget build(BuildContext context) {
    if (state.pendingEvents.isEmpty) return const SizedBox.shrink();

    final hasPending = state.pendingEvents.any((e) => e.syncStatus == AttendanceSyncStatus.pending);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppColors.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.access_time_rounded, color: AppColors.pending, size: 18),
              const SizedBox(width: 8),
              Text('Pending Actions (${state.pendingEvents.length})', style: Theme.of(context).textTheme.titleMedium),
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

class _PendingEventTile extends StatelessWidget {
  final AttendanceEvent event;

  const _PendingEventTile({required this.event});

  @override
  Widget build(BuildContext context) {
    final isPending = event.syncStatus == AttendanceSyncStatus.pending;
    final isCheckIn = event.type == AttendanceEventType.checkIn;
    final label = isCheckIn ? 'Check-In' : 'Check-Out';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: (isPending ? AppColors.pending : AppColors.error).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isCheckIn ? Icons.login_rounded : Icons.logout_rounded,
              size: 18,
              color: isPending ? AppColors.pending : AppColors.error,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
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
