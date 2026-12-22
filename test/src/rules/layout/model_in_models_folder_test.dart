// Copyright (C) 2026 Fiber
//
// All rights reserved. This script, including its code and logic, is the
// exclusive property of Fiber. Redistribution, reproduction,
// or modification of any part of this script is strictly prohibited
// without prior written permission from Fiber.
//
// Conditions of use:
// - The code may not be copied, duplicated, or used, in whole or in part,
//   for any purpose without explicit authorization.
// - Redistribution of this code, with or without modification, is not
//   permitted unless expressly agreed upon by Fiber.
// - The name "Fiber" and any associated branding, logos, or
//   trademarks may not be used to endorse or promote derived products
//   or services without prior written approval.
//
// Disclaimer:
// THIS SCRIPT AND ITS CODE ARE PROVIDED "AS IS" WITHOUT WARRANTY OF ANY KIND,
// EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE, OR NON-INFRINGEMENT. IN NO EVENT SHALL
// Fiber BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
// EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING BUT NOT LIMITED TO LOSS OF USE,
// DATA, PROFITS, OR BUSINESS INTERRUPTION) ARISING OUT OF OR RELATED TO THE USE
// OR INABILITY TO USE THIS SCRIPT, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
//
// Unauthorized copying or reproduction of this script, in whole or in part,
// is a violation of applicable intellectual property laws and will result
// in legal action.

import 'package:fiber_services_lints/src/rules/layout/model_in_models_folder.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ModelInModelsFolderTest);
  });
}

@reflectiveTest
final class ModelInModelsFolderTest extends ServicesRuleTest {
  static const String _file = 'src/tasks/task_service.dart';

  static const String _service = '''
abstract interface class TaskService {
  void add();
}

@Service()
final class TaskServiceImpl extends ServiceImpl implements TaskService {
  @override
  void add() {}
}
''';

  @override
  void setUp() {
    rule = ModelInModelsFolder();
    super.setUp();
  }

  Future<void> test_serviceFile() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        'const int maxTitle = 120;\n'
        'final Duration _timeout = Duration(seconds: 1);\n'
        '\n'
        "@Log(tag: 'tasks')\n"
        'abstract final class TaskLogs {\n'
        "  @InfoLog('Task added.')\n"
        '  void added();\n'
        '}\n'
        '\n'
        "@Analytics(tag: 'task')\n"
        'abstract final class TaskAnalytics {\n'
        '  @Track()\n'
        '  void added({required int costMinorUnits});\n'
        '}\n'
        '\n'
        '$_service\n'
        'extension on TaskServiceImpl {\n'
        '  void reload() => print(_timeout);\n'
        '}\n';

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_privateHelpers() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        '$_service\n'
        'enum _Step { send }\n'
        '\n'
        'final class _Batch {}\n'
        '\n'
        'typedef _Rows = List<int>;\n'
        '\n'
        'void _log(_Step step, _Batch batch, _Rows rows) {}\n';

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_serviceReadAsItselfAndContractWithoutImplementation() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        '@Service()\n'
        'final class LaunchCounterService extends ServiceImpl {}\n'
        '\n'
        'abstract interface class ClockService {}\n';

    // Assert
    await assertInFile(file: 'src/stats/launch_counter_service.dart', code: code);
  }

  Future<void> test_job() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        'final class CountJob extends JobTask {\n'
        '  const CountJob();\n'
        '}\n';

    // Assert
    await assertInFile(file: 'src/jobs/count_job.dart', code: code);
  }

  Future<void> test_modelInItsOwnFile() async {
    // Arrange
    const code = 'final class Task {}\n';

    // Assert
    await assertInFile(file: 'src/tasks/task.dart', code: code, at: <String>['Task']);
  }

  Future<void> test_everyKindOfModel() async {
    // Arrange
    const code =
        'enum SyncSkipReason { offline }\n'
        '\n'
        'extension type const TaskId(int value) {}\n'
        '\n'
        'mixin Named {}\n'
        '\n'
        'extension CostText on int {}\n'
        '\n'
        'typedef Rows = List<int>;\n'
        '\n'
        'int costOf(int value) => value;\n'
        '\n'
        'var counter = 0;\n'
        '\n'
        'abstract interface class TaskStore {}\n';

    // Assert
    await assertInFile(
      file: 'src/tasks/task.dart',
      code: code,
      at: <String>['SyncSkipReason', 'TaskId', 'Named', 'CostText', 'Rows', 'TaskStore'],
    );
  }

  Future<void> test_enumOfAService() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        'enum TaskSource { server, local }\n'
        '\n'
        'abstract interface class TaskService {}\n'
        '\n'
        '@Service()\n'
        'final class TaskServiceImpl extends ServiceImpl implements TaskService {}\n';

    // Assert
    await assertInFile(file: 'src/tasks/task_service.dart', code: code);
  }

  Future<void> test_functionNextToAService() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        'abstract interface class TaskService {}\n'
        '\n'
        '@Service()\n'
        'final class TaskServiceImpl extends ServiceImpl implements TaskService {}\n'
        '\n'
        'int costOf(int value) => value;\n';

    // Assert
    await assertInFile(file: 'src/tasks/task_service.dart', code: code, at: <String>['costOf']);
  }

  Future<void> test_modelNextToAService() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        '$_service\n'
        'final class TaskTitleEmptyError extends Error {}\n';

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['TaskTitleEmptyError']);
  }

  Future<void> test_inModels() async {
    // Arrange
    const code = 'final class Task {}\n\nenum SyncSkipReason { offline }\n';

    // Assert
    await assertInFile(file: 'models/tasks/task.dart', code: code);
  }

  Future<void> test_libraryOfThePackage() async {
    // Arrange
    const code = 'final class Task {}\n';

    // Assert
    await assertInFile(file: 'services.dart', code: code);
  }

  Future<void> test_generatedFile() async {
    // Arrange
    const code = 'final class TaskRowDraft {}\n';

    // Assert
    await assertInFile(file: 'src/tasks/task_row.g.dart', code: code);
  }

  Future<void> test_eventStays() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        "@Event('task_added')\n"
        'final class TaskAdded {\n'
        '  const TaskAdded();\n'
        '}\n'
        '\n'
        '$_service';

    // Assert
    await assertInFile(file: _file, code: code);
  }
}
