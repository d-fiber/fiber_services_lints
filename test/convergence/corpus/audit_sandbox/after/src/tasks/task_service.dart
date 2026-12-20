import 'package:fiber_services/fiber_services.dart';
import 'package:services/src/sync/sync_service.dart';

part '../../gen/jobs/tasks/task_service.g.dart';

@Job('upload_task')
final class UploadTask extends JobTask {
  final String title;

  const UploadTask(this.title);

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}

/// The tasks of the user.
abstract interface class TaskService {
  /// Adds a task.
  Future<void> add(String title);
}

@Service()
final class TaskServiceImpl extends ServiceImpl implements TaskService {
  final SyncService _sync;

  TaskServiceImpl(this._sync);

  @override
  Future<void> add(String title) async {
    await runSync();
    await enqueueUploadTask(title);
  }
}

extension on TaskServiceImpl {
  Future<void> runSync() => _sync.sync();

  Future<JobId> enqueueUploadTask(String title) => jobs.tasks.uploadTask.add(UploadTask(title));
}
