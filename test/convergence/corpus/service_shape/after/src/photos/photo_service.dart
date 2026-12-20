import 'package:fiber_services/fiber_services.dart';

part '../../gen/jobs/photos/photo_service.g.dart';

@Job('upload_photo')
final class UploadPhoto extends JobTask {
  final String path;

  const UploadPhoto(this.path);

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}

/// The photos of the user.
abstract interface class PhotoService {
  /// Uploads the photo at [path].
  Future<void> upload(String path);
}

@Service()
final class PhotoServiceImpl extends ServiceImpl implements PhotoService {
  @override
  Future<void> upload(String path) => enqueueUploadPhoto(path);
}

extension on PhotoServiceImpl {
  Future<JobId> enqueueUploadPhoto(String path) => jobs.photos.uploadPhoto.add(UploadPhoto(path));
}
