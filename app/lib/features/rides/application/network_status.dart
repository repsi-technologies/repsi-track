import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:internet_connection_checker_plus/internet_connection_checker_plus.dart';

/// Network module per CLAUDE.md: online/offline, wifi/cellular only.
/// No SIM detection or switching.
enum NetworkKind { wifi, mobile, ethernet, other, none }

class NetworkStatus {
  const NetworkStatus({required this.kind, required this.internetReachable});
  final NetworkKind kind;
  final bool internetReachable;
  bool get online => kind != NetworkKind.none && internetReachable;

  String get label => switch (kind) {
    NetworkKind.wifi => 'Wi-Fi',
    NetworkKind.mobile => 'Mobile data',
    NetworkKind.ethernet => 'Ethernet',
    NetworkKind.other => 'Connected',
    NetworkKind.none => 'No connection',
  };
}

NetworkKind _kindOf(List<ConnectivityResult> r) {
  if (r.contains(ConnectivityResult.wifi)) return NetworkKind.wifi;
  if (r.contains(ConnectivityResult.mobile)) return NetworkKind.mobile;
  if (r.contains(ConnectivityResult.ethernet)) return NetworkKind.ethernet;
  if (r.every((x) => x == ConnectivityResult.none)) return NetworkKind.none;
  return NetworkKind.other;
}

/// Live network status; re-checks real reachability on every change.
final networkStatusProvider = StreamProvider<NetworkStatus>((ref) async* {
  final conn = Connectivity();
  Future<NetworkStatus> check(List<ConnectivityResult> r) async {
    final kind = _kindOf(r);
    final reachable = kind == NetworkKind.none
        ? false
        : await InternetConnection().hasInternetAccess;
    return NetworkStatus(kind: kind, internetReachable: reachable);
  }

  yield await check(await conn.checkConnectivity());
  await for (final r in conn.onConnectivityChanged) {
    yield await check(r);
  }
});
