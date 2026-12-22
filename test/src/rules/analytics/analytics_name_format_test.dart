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

import 'package:fiber_services_lints/src/fixes/naming/write_name_in_snake_case.dart';
import 'package:fiber_services_lints/src/rules/analytics/analytics_name_format.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(AnalyticsNameFormatTest);
  });
}

@reflectiveTest
final class AnalyticsNameFormatTest extends ServicesRuleTest {
  static const String _file = 'src/tasks/task_sync_service.dart';

  @override
  void setUp() {
    rule = AnalyticsNameFormat();
    super.setUp();
  }

  /// A group whose annotation has [arguments].
  static String _groupOf(String arguments) =>
      '${ServicesRuleTest.import}@Analytics($arguments)\n'
      'abstract final class TaskSyncAnalytics {}\n';

  Future<void> test_snakeCaseTagAndName() async {
    // Arrange
    final code = _groupOf("tag: 'task_sync', name: 'sync'");

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_camelCaseTag() async {
    // Arrange
    final code = _groupOf("tag: 'taskSync'");

    // Assert
    await assertInFile(file: _file, code: code, at: <String>["'taskSync'"]);
  }

  Future<void> test_nameWithAHyphen() async {
    // Arrange
    final code = _groupOf("tag: 'task_sync', name: 'task-sync'");

    // Assert
    await assertInFile(file: _file, code: code, at: <String>["'task-sync'"]);
  }

  Future<void> test_fixWritesTheTagInSnakeCase() async {
    // Arrange
    final unit = await resolve(file: _file, code: _groupOf("tag: 'taskSync'"));

    // Act
    final fixed = await FixRunner(unit).fix(WriteNameInSnakeCase.new);

    // Assert
    expect(fixed, _groupOf("tag: 'task_sync'"));
  }
}
