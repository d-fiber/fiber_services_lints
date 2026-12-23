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
import 'package:fiber_services_lints/src/rules/logs/log_name_format.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(LogNameFormatTest);
  });
}

@reflectiveTest
final class LogNameFormatTest extends ServicesRuleTest {
  static const String _file = 'src/tasks/task_service.dart';

  static String _groupOf(String annotation) =>
      '${ServicesRuleTest.import}'
      '$annotation\n'
      'abstract final class TaskLogs {\n'
      "  @InfoLog('Loaded.')\n"
      '  void loaded();\n'
      '}\n';

  @override
  void setUp() {
    rule = LogNameFormat();
    super.setUp();
  }

  Future<void> test_snakeCase() async {
    // Assert
    await assertInFile(file: _file, code: _groupOf("@Log(tag: 'task_sync', name: 'task_syncing')"));
  }

  Future<void> test_tagInCamelCase() async {
    // Assert
    await assertInFile(file: _file, code: _groupOf("@Log(tag: 'taskSync')"), at: <String>["'taskSync'"]);
  }

  Future<void> test_tagInKebabCase() async {
    // Assert
    await assertInFile(file: _file, code: _groupOf("@Log(tag: 'task-sync')"), at: <String>["'task-sync'"]);
  }

  Future<void> test_nameInCamelCase() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _groupOf("@Log(tag: 'task', name: 'taskSyncing')"),
      at: <String>["'taskSyncing'"],
    );
  }

  Future<void> test_tagNotALiteral() async {
    // Arrange
    final code = "const String _tag = 'taskSync';\n\n${_groupOf('@Log(tag: _tag)')}".replaceFirst(
      ServicesRuleTest.import,
      '',
    );

    // Assert
    await assertInFile(file: _file, code: '${ServicesRuleTest.import}$code');
  }

  Future<void> test_messageNamesTheTag() async {
    // Arrange
    final unit = await resolve(file: _file, code: _groupOf("@Log(tag: 'taskSync')"));

    // Act
    final diagnostic = unit.diagnostics.singleWhere((each) => each.diagnosticCode == LogNameFormat.code);

    // Assert
    expect(diagnostic.message, startsWith("The log tag 'taskSync' is not in snake_case starting with a letter"));
    expect(diagnostic.correctionMessage, "Write it in snake_case, starting with a letter, such as 'task_sync'.");
  }

  Future<void> test_fixWritesTheSnakeCase() async {
    // Arrange
    final unit = await resolve(file: _file, code: _groupOf("@Log(tag: 'task-sync')"));

    // Act
    final fixed = await FixRunner(unit).fix(WriteNameInSnakeCase.new);

    // Assert
    expect(fixed, _groupOf("@Log(tag: 'task_sync')"));
  }
}
