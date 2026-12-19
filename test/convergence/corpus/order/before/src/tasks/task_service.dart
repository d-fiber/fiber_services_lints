import 'package:fiber_services/fiber_services.dart';

/// Keeps the tasks of the user.
abstract interface class TaskService {
  /// Adds a task named [title].
  void add(String title);

  /// The number of tasks.
  Observable<int> get count;
}

@Service()
final class TaskServiceImpl extends ServiceImpl implements TaskService {
  final ObservableInt _count = ObservableInt(value: 0);

  @override
  void add(String title) => incrementCount();

  @override
  Observable<int> get count => _count.observable();
}

extension on TaskServiceImpl {
  void incrementCount() => _count.value++;
}
