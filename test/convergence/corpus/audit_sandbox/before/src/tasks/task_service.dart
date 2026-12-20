import 'package:fiber_services/fiber_services.dart';
import 'package:services/src/sync/sync_service.dart';

part '../../gen/jobs/tasks/task_service.g.dart';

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
    await _sync.sync();
    await Jobs.enqueue(task: UploadTask(title));
  }
}

@Job('upload_task')
final class UploadTask extends JobTask {
  final String title;

  const UploadTask(this.title);

  @override
  Future<JobOutcome> run(JobContext context) async {
    return const JobOutcome.done();
  }
}
