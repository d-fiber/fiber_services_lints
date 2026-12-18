import 'package:fiber_services/fiber_services.dart';
import 'package:services/src/sync/sync_service.dart';

/// The tasks of the user.
abstract interface class TaskService {
  /// How many tasks were added.
  int get added;

  /// Adds a task.
  Future<void> add(String title);
}

@Service()
final class TaskServiceImpl extends ServiceImpl implements TaskService {
  final SyncService _sync;

  TaskServiceImpl(this._sync);

  int _added = 0;

  @override
  int get added => _added;

  @override
  Future<void> add(String title) async {
    incrementAdded();
    await runSync();
    await enqueueUploadTask(title);
  }
}

extension on TaskServiceImpl {
  void incrementAdded() => _added++;

  Future<void> runSync() => _sync.sync();

  Future<JobId> enqueueUploadTask(String title) => Jobs.enqueue(task: UploadTask(title));
}

@Job('upload_task')
final class UploadTask extends JobTask {
  final String title;

  const UploadTask(this.title);

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}
