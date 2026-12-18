import 'dart:async';

import 'package:fiber_services/fiber_services.dart';

/// Follows the network while the services run.
abstract interface class OfflineWatchService {}

@Service(isInternal: true)
final class OfflineWatchServiceImpl extends ServiceImpl implements OfflineWatchService {
  final ObservableBoolean _isOffline = ObservableBoolean();

  @override
  Future<void> init() async => listenToNetwork();

  @override
  Future<void> dispose() async {
    await cancelSubscriptions();
    await closeIsOffline();
  }

  StreamSubscription<DeviceNetwork>? _networkSub;
}

extension on OfflineWatchServiceImpl {
  Future<void> closeIsOffline() => _isOffline.close();

  Future<void> cancelSubscriptions() async => await _networkSub?.cancel();

  void listenToNetwork() =>
      _networkSub = daemon.network.stream.listen((network) => _isOffline.value = !network.isOnline);
}
