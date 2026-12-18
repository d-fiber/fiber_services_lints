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

import 'package:fiber_services_lints/src/rules/lifecycle/time_from_clock_service.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(TimeFromClockServiceTest);
  });
}

@reflectiveTest
final class TimeFromClockServiceTest extends ServicesRuleTest {
  @override
  void setUp() {
    rule = TimeFromClockService();
    super.setUp();
  }

  /// The file of the `ClockService` of the package, whose implementation
  /// reads [read].
  static String _clockOf(String read) =>
      '${ServicesRuleTest.import}'
      'abstract interface class ClockService {\n'
      '  DateTime now();\n'
      '}\n'
      '\n'
      '@Service(isInternal: true)\n'
      'final class ClockServiceImpl extends ServiceImpl implements ClockService {\n'
      '  const ClockServiceImpl();\n'
      '\n'
      '  @override\n'
      '  DateTime now() => $read;\n'
      '}\n';

  Future<void> test_inClockServiceImpl() async {
    // Arrange
    final code = _clockOf('DateTime.now()');

    // Assert
    await assertInFile(file: 'src/clock/clock_service.dart', code: code);
  }

  Future<void> test_readFromClockService() async {
    // Arrange
    const code =
        "import 'package:clock/clock.dart';\n"
        '${ServicesRuleTest.import}'
        'abstract interface class TaskService {}\n'
        '\n'
        '@Service()\n'
        'final class TaskServiceImpl extends ServiceImpl implements TaskService {\n'
        '  final ClockService _clock;\n'
        '\n'
        '  const TaskServiceImpl(this._clock);\n'
        '\n'
        '  DateTime get createdAt => _clock.now();\n'
        '}\n';

    // Assert
    await assertInFile(file: 'src/tasks/task_service.dart', code: code);
  }

  Future<void> test_inInitFile() async {
    // Arrange
    const code = 'DateTime firstLaunch() => DateTime.now();\n';

    // Assert
    await assertInFile(file: 'init.dart', code: code);
  }

  Future<void> test_inAFileNamedInitInSrc() async {
    // Arrange
    const code = 'DateTime firstLaunch() => DateTime.now();\n';

    // Assert
    await assertInFile(file: 'src/init.dart', code: code, at: <String>['=> ^DateTime.now()^']);
  }

  Future<void> test_outsideLib() async {
    // Arrange
    final file = newFile('$testPackageRootPath/test/today_test.dart', 'DateTime today() => DateTime.now();\n');

    // Assert
    await assertDiagnosticsInFile(file.path, const <Never>[]);
  }

  Future<void> test_inAnotherService() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        'abstract interface class TaskService {}\n'
        '\n'
        '@Service()\n'
        'final class TaskServiceImpl extends ServiceImpl implements TaskService {\n'
        '  DateTime get createdAt => DateTime.now();\n'
        '}\n';

    // Assert
    await assertInFile(file: 'src/tasks/task_service.dart', code: code, at: <String>['DateTime.now()']);
  }

  Future<void> test_inHelperOfAnotherService() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        'abstract interface class TaskService {}\n'
        '\n'
        '@Service()\n'
        'final class TaskServiceImpl extends ServiceImpl implements TaskService {}\n'
        '\n'
        'extension on TaskServiceImpl {\n'
        '  DateTime stamp() => DateTime.now();\n'
        '}\n';

    // Assert
    await assertInFile(file: 'src/tasks/task_service.dart', code: code, at: <String>['DateTime.now()']);
  }
}
