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
  Stream<int> get counts => readCounts();

  @override
  Future<void> sync() async {
    if (readIsAutoSyncOn()) {
      await updateSyncCount();
      addCounts();
    }
  }

  @override
  Future<void> init() async {
    createTimer();
    final network = await readNetwork();
    if (network?.isOnline ?? false) {
      await sync();
    }
  }

  @override
  Future<void> dispose() async {
    cancelTimer();
    await closeIsSyncing();
    await closeCounts();
  }
}

extension on SyncServiceImpl {
  Stream<int> readCounts() => _counts.stream;

  bool readIsAutoSyncOn() => _isAutoSyncOn.value;

  Future<bool> updateSyncCount() => _syncCount.update((count) => count + 1);

  void addCounts() => _counts.add(_syncCount.value);

  void createTimer() => _timer = Timer.periodic(const Duration(minutes: 5), (_) => sync());

  Future<DeviceNetwork?> readNetwork() => daemon.network.read();

  Future<void> closeIsSyncing() => _isSyncing.close();

  void cancelTimer() => _timer?.cancel();

  Future<void> closeCounts() => _counts.close();
}
