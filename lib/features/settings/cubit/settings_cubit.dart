import 'package:flutter_bloc/flutter_bloc.dart';
import 'settings_state.dart';

class SettingsCubit extends Cubit<SettingsState> {
  SettingsCubit()
      : super(
          const SettingsState(
            employee: {
              'name': 'Shereena J',
              'id': 'EMP-1001',
              'department': 'Marketing',
            },
            office: {
              'latitude': 12.9716,
              'longitude': 77.5946,
              'timezone': 'Asia/Kolkata',
            },
            appVersion: 'v1.0.0',
          ),
        );
}
