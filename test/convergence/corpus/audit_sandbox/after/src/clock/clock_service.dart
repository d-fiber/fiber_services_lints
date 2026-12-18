import 'package:fiber_services/fiber_services.dart';

/// The time of the app.
abstract interface class ClockService {
  /// The time now.
  DateTime now();
}

@Service(isInternal: true)
final class ClockServiceImpl extends ServiceImpl implements ClockService {
  const ClockServiceImpl();

  @override
  DateTime now() => toUtcNow();
}

extension on ClockServiceImpl {
  DateTime toUtcNow() => DateTime.now().toUtc();
}
