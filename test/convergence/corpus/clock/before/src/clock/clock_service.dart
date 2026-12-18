import 'package:fiber_services/fiber_services.dart';

/// The clock of the device.
abstract interface class ClockService {
  /// The time of the device, in UTC.
  DateTime now();
}

class ClockServiceImpl extends ServiceImpl implements ClockService {
  @override
  DateTime now() => DateTime.now().toUtc();
}
