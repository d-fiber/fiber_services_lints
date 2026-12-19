import 'dart:async';

import 'package:fiber_services/fiber_services.dart';

/// The unread messages of the open room.
abstract interface class ChatService {
  /// How many messages of the open room are unread.
  Observable<int> get unread;

  /// Opens a room, whose unread messages [unread] then counts.
  void open(String room);
}

@Service()
final class ChatServiceImpl extends ServiceImpl implements ChatService {
  final ObservableInt _unread = ObservableInt(value: 0);
  final StreamController<int> _counts = StreamController<int>.broadcast();

  @override
  Observable<int> get unread => _unread.observable();

  @override
  void open(String room) => listenToCounts();

  @override
  void init() => listenToNetwork();

  StreamSubscription<int>? _countsSub;
}

extension on ChatServiceImpl {
  void listenToCounts() {
    _countsSub?.cancel();
    _countsSub = null;

    _countsSub = _counts.stream.listen((count) => _unread.value = count);
  }

  void listenToNetwork() =>
      daemon.network.stream.listen((network) => _unread.value = network.isOnline ? _unread.value : 0);
}
