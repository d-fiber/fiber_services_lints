import 'package:fiber_services/fiber_services.dart';

/// The clock of the device.
abstract interface class ClockService {
  /// The time of the device, in UTC.
  DateTime now();
}

@Service()
final class ClockServiceImpl extends ServiceImpl implements ClockService {
  @override
  DateTime now() => toUtcNow();
}

extension on ClockServiceImpl {
  DateTime toUtcNow() => DateTime.now().toUtc();
}
