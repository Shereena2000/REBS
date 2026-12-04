import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../core/widgets/app_bottom_nav_bar.dart';
import '../features/dashboard/cubit/dashboard_cubit.dart';
import '../features/dashboard/pages/dashboard_page.dart';
import '../features/leave/cubit/leave_cubit.dart';
import '../features/leave/pages/my_leave_requests_page.dart';
import '../features/settings/cubit/settings_cubit.dart';
import '../features/settings/pages/settings_page.dart';
import 'cubit/navigation_cubit.dart';

class RootShell extends StatelessWidget {
  const RootShell({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => NavigationCubit(),
      child: Builder(
        builder: (context) {
          final pages = [
            BlocProvider(create: (_) => DashboardCubit()..loadDashboard(), child: const DashboardPage()),
            BlocProvider(create: (_) => LeaveCubit()..loadRequests(), child: const MyLeaveRequestsPage()),
            BlocProvider(create: (_) => SettingsCubit(), child: const SettingsPage()),
          ];

          return Scaffold(
            body: BlocBuilder<NavigationCubit, int>(
              builder: (context, currentIndex) {
                return IndexedStack(index: currentIndex, children: pages);
              },
            ),
            bottomNavigationBar: BlocBuilder<NavigationCubit, int>(
              builder: (context, currentIndex) {
                return AppBottomNavBar(
                  currentIndex: currentIndex,
                  onTap: (index) => context.read<NavigationCubit>().setIndex(index),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
