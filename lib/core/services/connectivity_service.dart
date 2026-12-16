import 'package:connectivity_plus/connectivity_plus.dart';

/// Tells whether the phone has a network. An interface, so tests can switch
/// the connection on and off.
abstract class ConnectivityService {
  Future<bool> isOnline();

  /// True or false each time the connection comes back or is lost.
  Stream<bool> get onlineChanges;
}

class ConnectivityPlusService implements ConnectivityService {
  ConnectivityPlusService({Connectivity? connectivity})
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  @override
  Future<bool> isOnline() async {
    return hasNetwork(await _connectivity.checkConnectivity());
  }

  @override
  Stream<bool> get onlineChanges =>
      _connectivity.onConnectivityChanged.map(hasNetwork).distinct();

  /// A network does not prove that the internet works (hotel Wi-Fi), so an
  /// upload can still fail and be retried later.
  static bool hasNetwork(List<ConnectivityResult> results) {
    return results.any(
      (ConnectivityResult result) => result != ConnectivityResult.none,
    );
  }
}
