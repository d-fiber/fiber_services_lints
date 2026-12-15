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

import 'package:fiber_services_lints/src/fixes/analytics/write_analytics_event_name.dart';
import 'package:fiber_services_lints/src/rules/analytics/analytics_event_name.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(AnalyticsEventNameTest);
  });
}

@reflectiveTest
final class AnalyticsEventNameTest extends ServicesRuleTest {
  static const String _file = 'models/cloud/tasks_sync_skipped.dart';

  @override
  void setUp() {
    rule = AnalyticsEventName();
    super.setUp();
  }

  /// An event `TasksSyncSkipped` that keeps its name, [name], in a static
  /// constant.
  static String _constantOf(String name) =>
      '${ServicesRuleTest.import}final class TasksSyncSkipped extends AnalytikaEvent {\n'
      "  static const AnalytikaEventName eventName = AnalytikaEventName('$name');\n"
      '\n'
      '  const TasksSyncSkipped();\n'
      '\n'
      '  @override\n'
      '  AnalytikaEventName get name => eventName;\n'
      '}\n';

  /// An event `TasksSyncSkipped` that gives its name, [name], from its
  /// getter.
  static String _getterOf(String name) =>
      '${ServicesRuleTest.import}final class TasksSyncSkipped extends AnalytikaEvent {\n'
      '  const TasksSyncSkipped();\n'
      '\n'
      '  @override\n'
      "  AnalytikaEventName get name => const AnalytikaEventName('$name');\n"
      '}\n';

  Future<void> test_constantNamedAfterTheClass() async {
    // Arrange
    final code = _constantOf('tasks_sync_skipped');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_getterNamedAfterTheClass() async {
    // Arrange
    final code = _getterOf('tasks_sync_skipped');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_abstractFamilyOfEvents() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}abstract base class SyncEvent extends AnalytikaEvent {\n'
        "  static const AnalytikaEventName other = AnalytikaEventName('sync');\n"
        '}\n';

    // Assert
    await assertInFile(file: 'models/cloud/sync_event.dart', code: code);
  }

  Future<void> test_classThatIsNotAnEvent() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}final class TasksSyncSkipped {\n'
        "  static const AnalytikaEventName eventName = AnalytikaEventName('skipped');\n"
        '}\n';

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_constantWithAnotherName() async {
    // Arrange
    final code = _constantOf('sync_skipped');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>["'sync_skipped'"]);
  }

  Future<void> test_getterWithAnotherName() async {
    // Arrange
    final code = _getterOf('TasksSyncSkipped');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>["'TasksSyncSkipped'"]);
  }

  Future<void> test_fixWritesTheNameOfTheClass() async {
    // Arrange
    final unit = await resolve(file: _file, code: _constantOf('sync_skipped'));

    // Act
    final fixed = await FixRunner(unit).fix(WriteAnalyticsEventName.new);

    // Assert
    expect(fixed, _constantOf('tasks_sync_skipped'));
  }

  Future<void> test_fixInTheGetter() async {
    // Arrange
    final unit = await resolve(file: _file, code: _getterOf('skipped'));

    // Act
    final fixed = await FixRunner(unit).fix(WriteAnalyticsEventName.new);

    // Assert
    expect(fixed, _getterOf('tasks_sync_skipped'));
  }

  Future<void> test_fixRunsWithFiberFix() async {
    // Arrange
    final unit = await resolve(file: _file, code: _constantOf('sync_skipped'));

    // Act
    final producer = await FixRunner(unit).producerOf(WriteAnalyticsEventName.new);

    // Assert
    expect(producer.canBeAppliedAutomatically, isTrue);
    expect(producer.fixKind, WriteAnalyticsEventName.kind);
    expect(producer.multiFixKind, WriteAnalyticsEventName.kind);
  }
}
