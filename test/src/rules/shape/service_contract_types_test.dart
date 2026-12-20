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

import 'package:fiber_services_lints/src/rules/shape/service_contract_types.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceContractTypesTest);
  });
}

@reflectiveTest
final class ServiceContractTypesTest extends ServicesRuleTest {
  static const String _file = 'src/tasks/task_service.dart';

  @override
  void setUp() {
    rule = ServiceContractTypes();
    super.setUp();
    write(file: 'models/tasks/task.dart', code: 'final class Task {}\n');
    write(
      file: 'models/tasks/task_row.dart',
      code: "${ServicesRuleTest.import}@Table(name: 'items')\nfinal class TaskRow {}\n",
    );
    write(
      file: 'models/settings/app_preferences.dart',
      code:
          '${ServicesRuleTest.import}abstract final class AppPreferences {\n'
          "  static final PreferenceBoolean showDone = PreferenceBoolean(key: 'show_done');\n"
          '}\n',
    );
    write(file: 'gen/database/tables.g.dart', code: 'final class ServicesTables {}\n');
  }

  /// A file whose contract has [members], after [imports].
  static String _fileOf({required String members, String imports = ''}) =>
      '${ServicesRuleTest.import}$imports'
      'abstract interface class TaskService {\n$members}\n\n'
      '@Service()\n'
      'abstract base class TaskServiceImpl extends ServiceImpl implements TaskService {}\n';

  Future<void> test_modelsAndDartTypes() async {
    // Arrange
    final code = _fileOf(
      imports: "import 'package:test/models/tasks/task.dart';\n\n",
      members: '  Observable<List<Task>> get tasks;\n\n  Future<void> rename(Map<String, Task> titles);\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_typeOfAnotherPackage() async {
    // Arrange
    final code = _fileOf(imports: "import 'package:clock/clock.dart';\n\n", members: '  ClockService get clock;\n');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_tableRowInATypeArgument() async {
    // Arrange
    final code = _fileOf(
      imports: "import 'package:test/models/tasks/task_row.dart';\n\n",
      members: '  Observable<List<TaskRow>> get rows;\n',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^TaskRow^>>']);
  }

  Future<void> test_generatedTypeAsAParameter() async {
    // Arrange
    final code = _fileOf(
      imports: "import 'package:test/gen/database/tables.g.dart';\n\n",
      members: '  void load(ServicesTables tables);\n',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^ServicesTables^ tables']);
  }

  Future<void> test_preferenceHolder() async {
    // Arrange
    final code = _fileOf(
      imports: "import 'package:test/models/settings/app_preferences.dart';\n\n",
      members: '  AppPreferences get preferences;\n',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^AppPreferences^ get']);
  }

  Future<void> test_implementationAndPrivateType() async {
    // Arrange
    final code =
        '${ServicesRuleTest.import}abstract interface class TaskService {\n'
        '  TaskServiceImpl get self;\n'
        '\n'
        '  _Draft get draft;\n'
        '}\n'
        '\n'
        'final class _Draft {}\n'
        '\n'
        '@Service()\n'
        'final class TaskServiceImpl extends ServiceImpl implements TaskService {\n'
        '  @override\n'
        '  TaskServiceImpl get self => this;\n'
        '\n'
        '  @override\n'
        '  _Draft get draft => _Draft();\n'
        '}\n';

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^TaskServiceImpl^ get self;', '^_Draft^ get draft;']);
  }

  Future<void> test_otherContractAndInternalType() async {
    // Arrange
    write(
      file: 'src/clock/clock_service.dart',
      code:
          '${ServicesRuleTest.import}abstract interface class LocalClockService {}\n\n'
          'final class Tick {}\n\n'
          '@Service()\n'
          'final class LocalClockServiceImpl extends ServiceImpl implements LocalClockService {}\n',
    );
    final code = _fileOf(
      imports: "import 'package:test/src/clock/clock_service.dart';\n\n",
      members: '  LocalClockService get clock;\n\n  Tick get tick;\n',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^Tick^ get']);
  }

  Future<void> test_event() async {
    // Arrange
    final code = _fileOf(members: '  Stream<TaskAdded> get added;\n').replaceFirst(
      'abstract interface',
      "@Event('task_added')\nfinal class TaskAdded {\n  const TaskAdded();\n}\n\nabstract interface",
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['Stream<^TaskAdded^>']);
  }
}
