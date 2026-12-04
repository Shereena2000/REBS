import 'package:connectivity_plus/connectivity_plus.dart';

/// Reports whether the device currently has a network path (Wi-Fi or
/// mobile data). This does not guarantee the mock server itself is
/// reachable — it only tells us whether it's worth attempting a request.
class ConnectivityService {
  final Connectivity _connectivity = Connectivity();

  Future<bool> isOnline() async {
    final results = await _connectivity.checkConnectivity();
    return _hasConnection(results);
  }

  /// Emits `true`/`false` whenever connectivity changes.
  Stream<bool> onConnectivityChanged() {
    return _connectivity.onConnectivityChanged.map(_hasConnection);
  }

  bool _hasConnection(List<ConnectivityResult> results) {
    return results.any((r) => r != ConnectivityResult.none);
  }
}
