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
  StreamSubscription<DeviceNetwork>? _networkSub;
  StreamSubscription<int>? _pendingSub;

  @override
  Observable<int> get pending => _pending.toObservable();

  @override
  Future<void> init() async => listenToNetwork();

  @override
  Future<void> dispose() async {
    await _networkSub?.cancel();
    await _pendingSub?.cancel();
    await _pending.close();
    await _messages.close();
  }
}

extension on MessageServiceImpl {
  void listenToNetwork() {
    _networkSub?.cancel();
    _networkSub = null;

    _networkSub = daemon.network.stream.listen(onNetwork);
  }

  void onNetwork(DeviceNetwork network) {
    _pendingSub?.cancel();
    _pendingSub = null;
    if (!network.isOnline) return;
    listenToMessages();
  }

  void listenToMessages() => _pendingSub = _messages.stream.listen(onMessages);

  void onMessages(int count) => _pending.value = count;
}
