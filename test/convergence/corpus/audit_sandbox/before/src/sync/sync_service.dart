import 'dart:async';

import 'package:fiber_services/fiber_services.dart';

final PreferenceBoolean _isAutoSyncOn = PreferenceBoolean(key: 'auto_sync');
final PreferenceInt _syncCount = PreferenceInt(key: 'sync_count');

/// Syncs the tasks.
abstract interface class SyncService {
  /// Whether a sync runs.
  Observable<bool> get isSyncing;

  /// The number of syncs, each time it changes.
  Stream<int> get counts;

  /// Syncs now.
  Future<void> sync();
}

@Service()
final class SyncServiceImpl extends ServiceImpl implements SyncService {
  SyncServiceImpl();

  final ObservableBoolean _isSyncing = ObservableBoolean();
  final StreamController<int> _counts = StreamController<int>.broadcast();
  Timer? _timer;

  @override
  Observable<bool> get isSyncing => _isSyncing.toObservable();

  @override
  Stream<int> get counts => _counts.stream;

  @override
  Future<void> sync() async {
    if (_isAutoSyncOn.value) {
      await _syncCount.update((count) => count + 1);
      _counts.add(_syncCount.value);
    }
  }

  @override
  Future<void> init() async {
    _timer = Timer.periodic(const Duration(minutes: 5), (_) => sync());
    final network = await daemon.network.read();
    if (network?.isOnline ?? false) {
      await sync();
    }
  }

  @override
  Future<void> dispose() async {
    _timer?.cancel();
  }
}
