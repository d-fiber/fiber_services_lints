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
  /// Sends the tasks now.
  Future<void> sync();

  /// The time of the device, in UTC.
  DateTime checkedAt();

  /// Whether a sync runs now.
  Observable<bool> get isSyncing;
}

@Service()
final class SyncServiceImpl extends ServiceImpl implements SyncService {
  final TaskService _task;

  final ClockService _clock;

  SyncServiceImpl({required this._task, required this._clock});

  final ObservableBoolean _isSyncing = ObservableBoolean();

  @override
  Future<void> sync() async {
    await enqueueTask();
    await uploadTasks();
  }

  @override
  DateTime checkedAt() => _clock.now();

  @override
  Observable<bool> get isSyncing => _isSyncing.observable();

  @override
  FutureOr<void> init() async {
    await uploadTasks();
  }
}

extension on SyncServiceImpl {
  Future<JobId> enqueueTask() => Jobs.enqueue(task: const AddSyncTask());

  Future<void> uploadTasks() async {
    _isSyncing.value = true;
    _task.add('upload');
    await Future<void>.delayed(Duration.zero);
    _isSyncing.value = false;
  }
}
