class SettingsState {
  final Map<String, dynamic> employee;
  final Map<String, dynamic> office;
  final String appVersion;

  const SettingsState({
    required this.employee,
    required this.office,
    required this.appVersion,
  });
}
