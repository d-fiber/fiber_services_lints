import 'dart:async';

import 'package:fiber_services/fiber_services.dart';

/// Follows the network while the services run.
abstract interface class OfflineWatchService {}

@Service(isInternal: true)
final class OfflineWatchServiceImpl extends ServiceImpl implements OfflineWatchService {
  final ObservableBoolean _isOffline = ObservableBoolean();

  StreamSubscription<DeviceNetwork>? _networkSub;

  @override
  Future<void> init() async {
    _networkSub = daemon.network.stream.listen((network) => _isOffline.value = !network.isOnline);
  }

  @override
  Future<void> dispose() async {
    await _networkSub?.cancel();
    await _isOffline.close();
  }
}
