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

import '../../gen/services.g.dart';
import '../clock/clock_service.dart';
import '../tasks/task_service.dart';

part '../../gen/jobs/sync/sync_service.g.dart';

/// Adds a task each time the device comes back online.
@Job(name: 'add_sync_task')
final class AddSyncTask extends JobTask {
  const AddSyncTask();

  @override
  Future<JobOutcome> run(JobContext context) async {
    Services.tasks.task.add('sync');
    return const JobOutcome.done();
  }
}

/// Sends the tasks to the server.
abstract interface class SyncService {
  /// Whether a sync runs now.
  Observable<bool> get isSyncing;

  /// The time of the device, in UTC.
  DateTime checkedAt();

  /// Sends the tasks now.
  Future<void> sync();
}

@Service()
final class SyncServiceImpl extends ServiceImpl implements SyncService {
  final ClockService _clock;
  final TaskService _task;

  SyncServiceImpl({required this._clock, required this._task});

  final ObservableBoolean _isSyncing = ObservableBoolean();

  @override
  Observable<bool> get isSyncing => _isSyncing.observable();

  @override
  DateTime checkedAt() => nowClock();

  @override
  Future<void> sync() async {
    await enqueueTask();
    await uploadTasks();
  }

  @override
  Future<void> initialize() => uploadTasks();
}

extension on SyncServiceImpl {
  DateTime nowClock() => _clock.now();

  Future<JobId> enqueueTask() => jobs.sync.addSyncTask.add(task: const AddSyncTask());

  Future<void> uploadTasks() async {
    _isSyncing.value = true;
    _task.add('upload');
    await Future<void>.delayed(Duration.zero);
    _isSyncing.value = false;
  }
}
