import 'package:fiber_services/fiber_services.dart';

/// Follows the network while the services run.
abstract interface class OfflineWatchService {}

@Service(isInternal: true)
final class OfflineWatchServiceImpl extends ServiceImpl implements OfflineWatchService {
  final ObservableBoolean _isOffline = ObservableBoolean();

  @override
  Future<void> init() async => listenToNetwork();
}

extension on OfflineWatchServiceImpl {
  void listenToNetwork() => daemon.network.stream.listen((network) => _isOffline.value = !network.isOnline);
}
