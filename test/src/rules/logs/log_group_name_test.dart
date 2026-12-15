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

import 'package:fiber_services_lints/src/fixes/logs/rename_log_group.dart';
import 'package:fiber_services_lints/src/rules/logs/log_group_name.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(LogGroupNameTest);
  });
}

@reflectiveTest
final class LogGroupNameTest extends ServicesRuleTest {
  static const String _file = 'src/tasks/task_service.dart';

  static const String _service = '''
abstract interface class TaskService {
  void add();
}

@Service()
final class TaskServiceImpl extends ServiceImpl implements TaskService {
  @override
  void add() => TaskLogs.count;
}
''';

  @override
  void setUp() {
    rule = LogGroupName();
    super.setUp();
  }

  /// A file of `TaskService` whose group is [name], with the tag [tag].
  static String _fileOf({required String name, required String tag}) =>
      "${ServicesRuleTest.import}@LogMessages(tag: '$tag')\n"
      'abstract final class $name {\n'
      '  static const int count = 0;\n'
      '}\n\n'
      '${_service.replaceAll('TaskLogs', name)}';

  Future<void> test_namedAfterItsService() async {
    // Arrange
    final code = _fileOf(name: 'TaskLogs', tag: 'task');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_nameOfTwoWords() async {
    // Arrange
    final code = _fileOf(name: 'LaunchCounterLogs', tag: 'launch_counter').replaceAll('Task', 'LaunchCounter');

    // Assert
    await assertInFile(file: 'src/launch/launch_counter_service.dart', code: code);
  }

  Future<void> test_serviceReadAsItself() async {
    // Arrange
    const code =
        "${ServicesRuleTest.import}@LogMessages(tag: 'sync')\n"
        'abstract final class SyncLogs {}\n\n'
        '@Service()\n'
        'final class SyncService extends ServiceImpl {}\n';

    // Assert
    await assertInFile(file: 'src/cloud/sync_service.dart', code: code);
  }

  Future<void> test_fileWithoutService() async {
    // Arrange
    const code =
        "${ServicesRuleTest.import}@LogMessages(tag: 'other')\n"
        'abstract final class OtherLogs {}\n';

    // Assert
    await assertInFile(file: 'src/cloud/sync_logs.dart', code: code);
  }

  Future<void> test_tagThatIsNotAPlainString() async {
    // Arrange
    final code = _fileOf(
      name: 'TaskLogs',
      tag: r'${_tag}',
    ).replaceFirst('@LogMessages', "const _tag = 'x';\n\n@LogMessages");

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_wrongName() async {
    // Arrange
    final code = _fileOf(name: 'TodoLogs', tag: 'task');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['TodoLogs']);
  }

  Future<void> test_wrongTag() async {
    // Arrange
    final code = _fileOf(name: 'TaskLogs', tag: 'tasks');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>["'tasks'"]);
  }

  Future<void> test_wrongNameAndTag() async {
    // Arrange
    final code = _fileOf(name: 'TodoLogs', tag: 'todo');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['TodoLogs']);
  }

  Future<void> test_generatedFile() async {
    // Arrange
    final code = _fileOf(name: 'TodoLogs', tag: 'todo');

    // Assert
    await assertInFile(file: 'gen/task_service.dart', code: code);
  }

  Future<void> test_fixRenamesTheGroupAndItsUses() async {
    // Arrange
    final unit = await resolve(
      file: _file,
      code: _fileOf(name: 'TodoLogs', tag: 'todo'),
    );

    // Act
    final fixed = await FixRunner(unit).fix(RenameLogGroup.new);

    // Assert
    expect(fixed, _fileOf(name: 'TaskLogs', tag: 'task'));
  }

  Future<void> test_fixWritesTheTag() async {
    // Arrange
    final unit = await resolve(
      file: _file,
      code: _fileOf(name: 'TaskLogs', tag: 'tasks'),
    );

    // Act
    final fixed = await FixRunner(unit).fix(RenameLogGroup.new);

    // Assert
    expect(fixed, _fileOf(name: 'TaskLogs', tag: 'task'));
  }

  void test_getterFollowsTheTag() {
    // Act
    final getter = LogGroupName.getterOf('launch_counter');

    // Assert
    expect(getter, 'launchCounter');
  }

  Future<void> test_fixRunsWithFiberFix() async {
    // Arrange
    final unit = await resolve(
      file: _file,
      code: _fileOf(name: 'TodoLogs', tag: 'todo'),
    );

    // Act
    final producer = await FixRunner(unit).producerOf(RenameLogGroup.new);

    // Assert
    expect(producer.canBeAppliedAutomatically, isTrue);
    expect(producer.fixKind, RenameLogGroup.kind);
    expect(producer.multiFixKind, RenameLogGroup.kind);
  }
}
