import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/theme/app_colors.dart';
import '../cubit/settings_cubit.dart';
import '../cubit/settings_state.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: BlocBuilder<SettingsCubit, SettingsState>(
        builder: (context, state) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 24,
                      backgroundColor: AppColors.surfaceLight,
                      child: Icon(Icons.person_rounded, color: AppColors.textSecondary),
                    ),
                    const SizedBox(width: 14),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Employee Details', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                        Text(state.employee['name'] as String, style: Theme.of(context).textTheme.titleMedium),
                        Text(
                          '${state.employee['id']} • ${state.employee['department']}',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _SettingsTile(
                icon: Icons.location_on_outlined,
                title: 'Office Location',
                subtitle: '${state.office['latitude']}, ${state.office['longitude']}',
              ),
              _SettingsTile(
                icon: Icons.access_time_rounded,
                title: 'Company Timezone',
                subtitle: state.office['timezone'] as String,
              ),
              _SettingsTile(
                icon: Icons.phone_iphone_rounded,
                title: 'App Version',
                subtitle: state.appVersion,
                showArrow: false,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool showArrow;

  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.showArrow = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: ListTile(
        leading: Icon(icon, color: AppColors.textSecondary),
        title: Text(title),
        subtitle: Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
        trailing: showArrow ? const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary) : null,
      ),
    );
  }
}
