import 'package:connectivity_plus/connectivity_plus.dart';

/// Whether the phone has a network (Wi-Fi, mobile data, ethernet or VPN).
///
/// A network doesn't promise the internet works; sync finds that out.
/// This only tells the app quickly when the network goes or comes back.
class ConnectivityService {
  ConnectivityService([Connectivity? connectivity])
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  static bool _hasNetwork(List<ConnectivityResult> results) =>
      results.any((r) => r != ConnectivityResult.none);

  /// The current state, then every change.
  Stream<bool> get networkChanges async* {
    yield _hasNetwork(await _connectivity.checkConnectivity());
    yield* _connectivity.onConnectivityChanged.map(_hasNetwork).distinct();
  }
}
