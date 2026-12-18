import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:internet_connection_checker_plus/internet_connection_checker_plus.dart';

import '../../tracking/application/tracking_providers.dart';

/// Network module per CLAUDE.md: online/offline, wifi/cellular only.
/// No SIM detection or switching.
enum NetworkKind { wifi, mobile, ethernet, other, none }

class NetworkStatus {
  const NetworkStatus({required this.kind, required this.internetReachable});
  final NetworkKind kind;
  final bool internetReachable;
  bool get online => kind != NetworkKind.none && internetReachable;

  /// Interface up but no internet (captive portal, dead mobile data).
  bool get limited => kind != NetworkKind.none && !internetReachable;

  String get label => switch (kind) {
    NetworkKind.wifi => 'Wi-Fi',
    NetworkKind.mobile => 'Mobile data',
    NetworkKind.ethernet => 'Ethernet',
    NetworkKind.other => 'Connected',
    NetworkKind.none => 'No connection',
  };

  String get headline => online
      ? 'Online'
      : limited
      ? 'No internet'
      : 'Offline';
}

NetworkKind _kindOf(List<ConnectivityResult> r) {
  if (r.contains(ConnectivityResult.wifi)) return NetworkKind.wifi;
  if (r.contains(ConnectivityResult.mobile)) return NetworkKind.mobile;
  if (r.contains(ConnectivityResult.ethernet)) return NetworkKind.ethernet;
  if (r.every((x) => x == ConnectivityResult.none)) return NetworkKind.none;
  return NetworkKind.other;
}

/// Live network status. Re-checks real reachability on every interface
/// change, and every 15 s while a ride is recording (docs/04 → Network
/// monitor) so a dead mobile connection is noticed without an event.
final networkStatusProvider = StreamProvider<NetworkStatus>((ref) {
  final riding = ref.watch(rideRecorderProvider.select((s) => s.active));
  final conn = Connectivity();
  final out = StreamController<NetworkStatus>();
  var last = const <ConnectivityResult>[];

  Future<void> emit(List<ConnectivityResult> r) async {
    last = r;
    final kind = _kindOf(r);
    try {
      final reachable =
          kind != NetworkKind.none &&
          await InternetConnection().hasInternetAccess;
      if (!out.isClosed) {
        out.add(NetworkStatus(kind: kind, internetReachable: reachable));
      }
    } catch (e, st) {
      if (!out.isClosed) out.addError(e, st);
    }
  }

  conn.checkConnectivity().then(emit, onError: out.addError);
  final sub = conn.onConnectivityChanged.listen(emit, onError: out.addError);
  final timer = riding
      ? Timer.periodic(const Duration(seconds: 15), (_) => emit(last))
      : null;
  ref.onDispose(() {
    sub.cancel();
    timer?.cancel();
    out.close();
  });
  return out.stream;
});
