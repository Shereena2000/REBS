import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:r_e_b_s/core/theme/app_theme.dart';
import 'package:r_e_b_s/features/dashboard/cubit/dashboard_cubit.dart';
import 'package:r_e_b_s/features/dashboard/domain/repository/dashboard_repository.dart';
import 'package:r_e_b_s/features/dashboard/pages/dashboard_page.dart';

/// A repository stand-in that always fails, so the widget test can exercise
/// the dashboard's loading -> error path without needing a real mock server
/// running (and without any real network I/O, so it's fast and deterministic).
class _ThrowingDashboardRepository extends DashboardRepository {
  @override
  Future<DashboardData> fetchDashboard() async {
    throw Exception('Could not reach the server.');
  }
}

void main() {
  testWidgets('Dashboard shows a loading indicator, then an error view with retry', (tester) async {
    final cubit = DashboardCubit(repository: _ThrowingDashboardRepository());
    addTearDown(cubit.close);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: BlocProvider.value(value: cubit, child: const DashboardPage()),
      ),
    );

    // Before the fetch resolves, the cubit's initial state is `loading`.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await cubit.loadDashboard();
    await tester.pump();

    // The fetch failed, so the page should now show the error view with a
    // way to retry — not a blank screen or a stuck spinner.
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
  });
}
