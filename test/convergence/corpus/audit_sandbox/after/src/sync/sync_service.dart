// Copyright (C) 2026 Fiber
//
// All rights reserved. This script, including its code and logic, is the
// exclusive property of Fiber. Redistribution, reproduction,
// or modification of any part of this script is strictly prohibited
// without prior written permission from Fiber.
//
// Conditions of use:
// - The code may not be copied, duplicated, or used, in whole or in part,
//   for any purpose without explicit authorization.
// - Redistribution of this code, with or without modification, is not
//   permitted unless expressly agreed upon by Fiber.
// - The name "Fiber" and any associated branding, logos, or
//   trademarks may not be used to endorse or promote derived products
//   or services without prior written approval.
//
// Disclaimer:
// THIS SCRIPT AND ITS CODE ARE PROVIDED "AS IS" WITHOUT WARRANTY OF ANY KIND,
// EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE, OR NON-INFRINGEMENT. IN NO EVENT SHALL
// Fiber BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
// EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING BUT NOT LIMITED TO LOSS OF USE,
// DATA, PROFITS, OR BUSINESS INTERRUPTION) ARISING OUT OF OR RELATED TO THE USE
// OR INABILITY TO USE THIS SCRIPT, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
//
// Unauthorized copying or reproduction of this script, in whole or in part,
// is a violation of applicable intellectual property laws and will result
// in legal action.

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
  Observable<bool> get isSyncing => _isSyncing.observable();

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
  Future<void> initialize() async {
    createSyncTimer();
    final network = await readNetwork();
    if (network?.isOnline ?? false) {
      await sync();
    }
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
}
