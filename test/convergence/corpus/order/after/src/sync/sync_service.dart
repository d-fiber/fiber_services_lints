import 'dart:async';

import 'package:fiber_services/fiber_services.dart';

import '../../gen/services.g.dart';
import '../clock/clock_service.dart';
import '../tasks/task_service.dart';

part '../../gen/jobs/sync/sync_service.g.dart';

/// Adds a task each time the device comes back online.
@Job('add_sync_task')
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
  Future<void> init() => uploadTasks();
}

extension on SyncServiceImpl {
  DateTime nowClock() => _clock.now();

  Future<JobId> enqueueTask() => jobs.sync.addSyncTask.add(const AddSyncTask());

  Future<void> uploadTasks() async {
    _isSyncing.value = true;
    _task.add('upload');
    await Future<void>.delayed(Duration.zero);
    _isSyncing.value = false;
  }
}
