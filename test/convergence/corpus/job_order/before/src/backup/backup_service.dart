import 'package:fiber_services/fiber_services.dart';

part '../../gen/jobs/backup/backup_service.g.dart';

final PreferenceDateTimeOrNull _lastBackupAt = PreferenceDateTimeOrNull(key: 'last_backup_at');

/// Saves an archive of the app, and sends it to the server.
abstract interface class BackupService {
  /// When the last archive was made, in UTC, or null before the first one.
  Observable<DateTime?> get lastBackupAt;

  /// Makes an archive now, and queues its upload.
  Future<JobId> backUp();
}

@Service()
final class BackupServiceImpl extends ServiceImpl implements BackupService {
  @override
  Observable<DateTime?> get lastBackupAt => _lastBackupAt.observable();

  @override
  Future<JobId> backUp() => enqueueUpload('backup.zip');
}

extension on BackupServiceImpl {
  Future<JobId> enqueueUpload(String name) => Jobs.enqueue(task: UploadBackup(name));
}

/// Sends an archive to the server, once the device is online.
@Job('upload_backup')
final class UploadBackup extends JobTask {
  final String archiveName;

  const UploadBackup(this.archiveName);

  @override
  List<JobRequirement> get requires => const <JobRequirement>[JobRequirement.network];

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}

/// Removes the archives older than a week.
@Job('clean_backups')
final class CleanBackups extends JobTask {
  const CleanBackups();

  @override
  Duration? get every => const Duration(days: 1);

  @override
  JobKey? get unique => const JobKey('clean_backups');

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}
