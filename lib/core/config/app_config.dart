import 'dart:io' show Platform;

/// Configuration for the single preconfigured employee's office and server.
///
/// Office coordinates default to Bengaluru. Change these two values to test
/// against a different office without touching any other file.
class AppConfig {
  AppConfig._();

  static const double officeLatitude = 12.9716;
  static const double officeLongitude = 77.5946;
  static const double geofenceRadiusMeters = 200;

  /// Company timezone expressed as a fixed UTC offset (Asia/Kolkata = +05:30).
  /// A real IANA timezone package is overkill for one configured office.
  static const Duration companyUtcOffset = Duration(hours: 5, minutes: 30);

  static const String employeeId = 'EMP-1001';

  /// Set this when running on a REAL phone/tablet (not an emulator/simulator)
  /// to your development machine's LAN IP — find it with `ipconfig getifaddr
  /// en0` (Mac Wi-Fi) — and make sure the phone is on the same Wi-Fi network
  /// as the machine running `dart run bin/mock_server.dart`. Leave it null
  /// for emulator/simulator use.
  static const String? physicalDeviceHost = null;

  /// 10.0.2.2 is the Android emulator's alias for the host machine's
  /// localhost — it does not exist on a real device or a real network,
  /// which is why a physical phone must use [physicalDeviceHost] instead.
  /// The iOS simulator shares the host's network directly, so it uses plain
  /// localhost.
  static String get apiBaseUrl {
    if (physicalDeviceHost != null) return physicalDeviceHost!;
    if (Platform.isAndroid) return 'http://10.0.2.2:8080';
    return 'http://localhost:8080';
  }
}
