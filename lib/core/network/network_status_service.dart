import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final networkStatusProvider =
    NotifierProvider<NetworkStatusController, NetworkStatus>(
  NetworkStatusController.new,
);

class NetworkStatusController extends Notifier<NetworkStatus> {
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  final Connectivity _connectivity = Connectivity();

  @override
  NetworkStatus build() {
    _checkInitialStatus();

    _subscription = _connectivity.onConnectivityChanged.listen((results) {
      state = NetworkStatus.fromConnectivityResults(results);
    });

    ref.onDispose(() {
      _subscription?.cancel();
    });

    return const NetworkStatus.unknown();
  }

  Future<void> _checkInitialStatus() async {
    final results = await _connectivity.checkConnectivity();
    state = NetworkStatus.fromConnectivityResults(results);
  }

  Future<bool> isOnlineNow() async {
    final results = await _connectivity.checkConnectivity();
    final status = NetworkStatus.fromConnectivityResults(results);
    state = status;
    return status.isOnline;
  }
}

class NetworkStatus {
  final bool isOnline;
  final bool isKnown;

  const NetworkStatus._({
    required this.isOnline,
    required this.isKnown,
  });

  const NetworkStatus.unknown()
      : this._(
          isOnline: true,
          isKnown: false,
        );

  const NetworkStatus.online()
      : this._(
          isOnline: true,
          isKnown: true,
        );

  const NetworkStatus.offline()
      : this._(
          isOnline: false,
          isKnown: true,
        );

  bool get isOffline => isKnown && !isOnline;

  static NetworkStatus fromConnectivityResults(List<ConnectivityResult> results) {
    if (results.isEmpty || results.every((result) => result == ConnectivityResult.none)) {
      return const NetworkStatus.offline();
    }

    return const NetworkStatus.online();
  }
}

class InternetAccessGuard {
  const InternetAccessGuard._();

  static Future<bool> isOnline() async {
    final results = await Connectivity().checkConnectivity();
    return results.isNotEmpty &&
        !results.every((result) => result == ConnectivityResult.none);
  }
}
