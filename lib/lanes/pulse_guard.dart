import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Connectivity oracle. Treats VPN, bluetooth and "other" as real
/// connectivity because paid installs often route through corporate /
/// carrier VPN profiles on the very first launch. Uses a 7 s DNS probe
/// so slow VPN tunnels don't flash the offline screen.
class PulseGuard {
  PulseGuard({Connectivity? connectivity})
      : _conn = connectivity ?? Connectivity();

  final Connectivity _conn;

  static const Set<ConnectivityResult> _liveInterfaces = <ConnectivityResult>{
    ConnectivityResult.wifi,
    ConnectivityResult.mobile,
    ConnectivityResult.ethernet,
    ConnectivityResult.vpn,
    ConnectivityResult.bluetooth,
    ConnectivityResult.other,
  };

  Future<bool> canReach() async {
    final List<ConnectivityResult> states = await _conn.checkConnectivity();
    if (!states.any(_liveInterfaces.contains)) return false;
    try {
      final List<InternetAddress> probe = await InternetAddress.lookup(
        'cloudflare.com',
      ).timeout(const Duration(seconds: 7));
      return probe.isNotEmpty && probe.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Stream<List<ConnectivityResult>> get stream => _conn.onConnectivityChanged;
}
