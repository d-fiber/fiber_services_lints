import '../src/tasks/task_service.dart';

abstract final class Services {
  static Future<void> initialize() async {}

  static const TasksServices tasks = TasksServices._();
}

final class TasksServices {
  const TasksServices._();

  TaskService get task => TaskServiceImpl();
}
