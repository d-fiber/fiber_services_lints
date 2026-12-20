import 'package:fiber_services/fiber_services.dart';

part '../../gen/jobs/photos/photo_service.g.dart';

/// The photos of the user.
abstract class PhotoService {
  /// Uploads the photo at [path].
  Future<void> upload(String path);
}

@Service()
class PhotoServiceImpl extends ServiceImpl implements PhotoService {
  PhotoServiceImpl();

  @override
  Future<void> upload(String path) => enqueueUploadPhoto(path);
}

extension on PhotoServiceImpl {
  Future<JobId> enqueueUploadPhoto(String path) => Jobs.enqueue(task: UploadPhoto(path));
}

final class UploadPhoto extends JobTask {
  final String path;

  const UploadPhoto(this.path);

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}
