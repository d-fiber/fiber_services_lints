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
  final ObservableBoolean _isSyncing = ObservableBoolean();
  final StreamController<int> _counts = StreamController<int>.broadcast();

  @override
  Observable<bool> get isSyncing => _isSyncing.toObservable();

  @override
  Stream<int> get counts => readCounts();

  @override
  Future<void> sync() async {
    if (readIsAutoSyncOn()) {
      await saveSyncCount();
      addCounts();
    }
  }

  @override
  Future<void> init() async {
    createSyncTimer();
    final network = await readNetwork();
    if (network?.isOnline ?? false) {
      await sync();
    }
  }

  @override
  Future<void> dispose() async {
    cancelSyncTimer();
    await closeIsSyncing();
    await closeCounts();
  }

  Timer? _syncTimer;
}

extension on SyncServiceImpl {
  Stream<int> readCounts() => _counts.stream;

  bool readIsAutoSyncOn() => _isAutoSyncOn.value;

  Future<bool> saveSyncCount() => _syncCount.update((count) => count + 1);

  void addCounts() => _counts.add(_syncCount.value);

  void createSyncTimer() => _syncTimer = Timer.periodic(const Duration(minutes: 5), (_) => sync());

  Future<DeviceNetwork?> readNetwork() => daemon.network.read();

  Future<void> closeIsSyncing() => _isSyncing.close();

  void cancelSyncTimer() => _syncTimer?.cancel();

  Future<void> closeCounts() => _counts.close();
}
