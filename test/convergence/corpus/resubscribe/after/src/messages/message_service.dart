import 'dart:async';

import 'package:fiber_services/fiber_services.dart';

/// The messages waiting to be sent.
abstract interface class MessageService {
  /// The number of messages waiting.
  Observable<int> get pending;
}

@Service()
final class MessageServiceImpl extends ServiceImpl implements MessageService {
  final ObservableInt _pending = ObservableInt(value: 0);
  final StreamController<int> _messages = StreamController<int>.broadcast();

  @override
  Observable<int> get pending => _pending.observable();

  @override
  Future<void> init() async => listenToNetwork();

  StreamSubscription<DeviceNetwork>? _networkSub;
  StreamSubscription<int>? _pendingSub;
}

extension on MessageServiceImpl {
  void listenToNetwork() => _networkSub = daemon.network.stream.listen((network) {
    if (!network.isOnline) return;
    listenToMessages();
  });

  void listenToMessages() {
    _pendingSub?.cancel();
    _pendingSub = null;

    _pendingSub = _messages.stream.listen((count) => _pending.value = count);
  }
}
