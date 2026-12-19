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

import 'package:fiber_services_lints/src/fixes/naming/rename_service_dependency.dart';
import 'package:fiber_services_lints/src/rules/naming/service_dependency_name.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceDependencyNameTest);
  });
}

@reflectiveTest
final class ServiceDependencyNameTest extends ServicesRuleTest {
  static const String _file = 'src/cloud/sync_service.dart';

  static String _dependency({required String contract, String annotation = '@Service()'}) =>
      '${ServicesRuleTest.import}'
      'abstract interface class $contract {}\n'
      '\n'
      '$annotation\n'
      'final class ${contract}Impl extends ServiceImpl implements $contract {}\n';

  static String _sync({required String imports, required String members}) =>
      '${ServicesRuleTest.import}'
      '$imports'
      '\n'
      'abstract interface class SyncService {\n'
      '  int count();\n'
      '}\n'
      '\n'
      '@Service()\n'
      'final class SyncServiceImpl extends ServiceImpl implements SyncService {\n'
      '$members'
      '}\n';

  static String _withTasks(String field) => _sync(
    imports: "import '../tasks/task_service.dart';\n",
    members:
        '  final TaskService $field;\n'
        '\n'
        '  SyncServiceImpl(this.$field);\n'
        '\n'
        '  @override\n'
        '  int count() => $field.hashCode;\n',
  );

  @override
  void setUp() {
    rule = ServiceDependencyName();
    super.setUp();
    write(
      file: 'src/tasks/task_service.dart',
      code: _dependency(contract: 'TaskService'),
    );
  }

  Future<void> test_namedAfterTheGetter() async {
    // Assert
    await assertInFile(file: _file, code: _withTasks('_task'));
  }

  Future<void> test_namedOtherwise() async {
    // Assert
    await assertInFile(file: _file, code: _withTasks('_tasks'), at: <String>['TaskService ^_tasks^;']);
  }

  Future<void> test_severalWords() async {
    // Arrange
    write(
      file: 'src/contacts/blocked_contact_service.dart',
      code: _dependency(contract: 'BlockedContactService'),
    );
    final code = _sync(
      imports: "import '../contacts/blocked_contact_service.dart';\n",
      members: '  final BlockedContactService _blocked;\n\n  SyncServiceImpl(this._blocked);\n\n  @override\n  int count() => 0;\n',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['BlockedContactService ^_blocked^;']);
  }

  Future<void> test_nameOfTheAnnotation() async {
    // Arrange
    write(
      file: 'src/flags/feature_flag_service.dart',
      code: _dependency(contract: 'FeatureFlagService', annotation: "@Service(name: 'flags')"),
    );
    final code = _sync(
      imports: "import '../flags/feature_flag_service.dart';\n",
      members:
          '  final FeatureFlagService _flags;\n\n  SyncServiceImpl(this._flags);\n\n  @override\n  int count() => 0;\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_namedParameters() async {
    // Arrange
    write(
      file: 'src/clock/clock_service.dart',
      code: _dependency(contract: 'ClockService'),
    );
    final code = _sync(
      imports: "import '../clock/clock_service.dart';\nimport '../tasks/task_service.dart';\n",
      members:
          '  final ClockService _clock;\n'
          '  final TaskService _tasks;\n'
          '\n'
          '  SyncServiceImpl({required this._clock, required this._tasks});\n'
          '\n'
          '  @override\n'
          '  int count() => _clock.hashCode + _tasks.hashCode;\n',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['TaskService ^_tasks^;']);
  }

  Future<void> test_fieldThatIsNotADependency() async {
    // Arrange
    final code = _sync(
      imports: "import '../tasks/task_service.dart';\n",
      members:
          '  final TaskService _task;\n'
          '\n'
          '  SyncServiceImpl(this._task);\n'
          '\n'
          '  int _runs = 0;\n'
          '\n'
          '  @override\n'
          '  int count() => _runs++ + _task.hashCode;\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_messageNamesTheField() async {
    // Arrange
    final unit = await resolve(file: _file, code: _withTasks('_tasks'));

    // Act
    final message = unit.diagnostics.single.message;

    // Assert
    expect(
      message,
      "'_tasks' keeps the 'TaskService': a dependency is named after the getter of its service, '_task'.",
    );
  }

  Future<void> test_fixRenamesTheFieldAndItsUses() async {
    // Arrange
    final unit = await resolve(file: _file, code: _withTasks('_tasks'));

    // Act
    final fixed = await FixRunner(unit).fix(RenameServiceDependency.new);

    // Assert
    expect(fixed, _withTasks('_task'));
  }

  Future<void> test_fixRenamesANamedParameter() async {
    // Arrange
    write(
      file: 'src/clock/clock_service.dart',
      code: _dependency(contract: 'ClockService'),
    );
    String code(String field) => _sync(
      imports: "import '../clock/clock_service.dart';\nimport '../tasks/task_service.dart';\n",
      members:
          '  final ClockService _clock;\n'
          '  final TaskService $field;\n'
          '\n'
          '  SyncServiceImpl({required this._clock, required this.$field});\n'
          '\n'
          '  @override\n'
          '  int count() => _clock.hashCode + $field.hashCode;\n',
    );
    final unit = await resolve(file: _file, code: code('_tasks'));

    // Act
    final fixed = await FixRunner(unit).fix(RenameServiceDependency.new);

    // Assert
    expect(fixed, code('_task'));
  }

  Future<void> test_fixRenamesTheLabelOfTheCallsInThePackage() async {
    // Arrange
    write(
      file: 'src/clock/clock_service.dart',
      code: _dependency(contract: 'ClockService'),
    );
    String bed(String label) =>
        "import 'src/clock/clock_service.dart';\n"
        "import 'src/cloud/sync_service.dart';\n"
        "import 'src/tasks/task_service.dart';\n"
        '\n'
        'SyncServiceImpl start({required ClockService clock, required TaskService tasks}) =>\n'
        '    SyncServiceImpl(clock: clock, $label: tasks);\n';
    final written = newFile('$testPackageLibPath/testing.dart', bed('tasks'));
    final unit = await resolve(
      file: _file,
      code: _sync(
        imports: "import '../clock/clock_service.dart';\nimport '../tasks/task_service.dart';\n",
        members:
            '  final ClockService _clock;\n'
            '  final TaskService _tasks;\n'
            '\n'
            '  SyncServiceImpl({required this._clock, required this._tasks});\n'
            '\n'
            '  @override\n'
            '  int count() => _clock.hashCode + _tasks.hashCode;\n',
      ),
    );

    // Act
    final fixed = await FixRunner(unit)
        .fixIn(factory: RenameServiceDependency.new, path: written.path, content: bed('tasks'));

    // Assert
    expect(fixed, bed('task'));
  }

  Future<void> test_fixLeavesANameAlreadyTaken() async {
    // Arrange
    final code = _sync(
      imports: "import '../tasks/task_service.dart';\n",
      members:
          '  final TaskService _tasks;\n'
          '\n'
          '  SyncServiceImpl(this._tasks);\n'
          '\n'
          '  final int _task = 0;\n'
          '\n'
          '  @override\n'
          '  int count() => _task + _tasks.hashCode;\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(RenameServiceDependency.new);

    // Assert
    expect(fixed, code);
  }
}
