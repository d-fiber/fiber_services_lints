import 'package:fiber_services/fiber_services.dart';

import '../clock/clock_service.dart';

/// Tells when a reminder is due.
abstract interface class ReminderService {
  /// Whether a reminder set at [at] is due now.
  bool isDue(DateTime at);
}

@Service()
final class ReminderServiceImpl extends ServiceImpl implements ReminderService {
  final ClockService _time;

  ReminderServiceImpl(this._time);

  @override
  bool isDue(DateTime at) => isPast(at);
}

extension on ReminderServiceImpl {
  bool isPast(DateTime at) => !at.isAfter(_time.now());
}
