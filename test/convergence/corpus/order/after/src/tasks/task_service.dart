import 'package:fiber_services/fiber_services.dart';

/// Keeps the tasks of the user.
abstract interface class TaskService {
  /// The number of tasks.
  Observable<int> get count;

  /// Adds a task named [title].
  void add(String title);
}

@Service()
final class TaskServiceImpl extends ServiceImpl implements TaskService {
  final ObservableInt _count = ObservableInt(value: 0);

  @override
  Observable<int> get count => _count.observable();

  @override
  void add(String title) => incrementCount();
}

extension on TaskServiceImpl {
  void incrementCount() => _count.value++;
}
