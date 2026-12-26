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

import 'package:fiber_services_lints/src/fixes/lifecycle/inline_into_initialize.dart';
import 'package:fiber_services_lints/src/rules/lifecycle/initialize_functions.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() => defineReflectiveSuite(() => defineReflectiveTests(InitializeFunctionsTest));

@reflectiveTest
final class InitializeFunctionsTest extends ServicesRuleTest {
  @override
  void setUp() {
    rule = InitializeFunctions();
    super.setUp();
  }

  Future<void> test_initFile() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        '@Initialize()\n'
        'Future<void> initializeDatabase() async {}\n'
        '\n'
        '@Initialize()\n'
        'void readFlags() => print(_lastLaunch);\n'
        '\n'
        "final PreferenceBoolean _lastLaunch = PreferenceBoolean(key: 'init.last_launch');\n";

    // Assert
    await assertInFile(file: 'init.dart', code: code);
  }

  Future<void> test_shapesTheBuildRefuses() async {
    // Arrange
    const code =
        "${ServicesRuleTest.import}import 'dart:async';\n\n"
        '@Initialize()\n'
        'void openLate() async {}\n'
        '\n'
        '@Initialize()\n'
        'FutureOr<void> openOr() {}\n'
        '\n'
        '@Initialize()\n'
        'Future<void>? openMaybe() => null;\n'
        '\n'
        '@Initialize()\n'
        'Future<void> openWith(int count) async {}\n'
        '\n'
        '@Initialize()\n'
        'void openOf<T>() {}\n'
        '\n'
        '@Initialize()\n'
        'void _openPrivate() {}\n'
        '\n'
        '@Initialize()\n'
        'openUntyped() {}\n'
        '\n'
        '@Initialize()\n'
        'Iterable<int> openMany() sync* {}\n';

    // Assert
    await assertInFile(
      file: 'init.dart',
      code: code,
      at: <String>[
        '^openLate^',
        '^openOr^',
        '^openMaybe^',
        '^openWith^',
        '^openOf^',
        '^_openPrivate^',
        '^openUntyped^',
        '^openMany^',
      ],
    );
  }

  Future<void> test_otherDeclarationsOfTheInitFile() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        "export 'dart:async';\n"
        '\n'
        'const int retries = 3;\n'
        '\n'
        "final PreferenceBoolean lastLaunch = PreferenceBoolean(key: 'init.last_launch');\n"
        '\n'
        'void initializeDatabase() {}\n';

    // Assert
    await assertInFile(
      file: 'init.dart',
      code: code,
      at: <String>[
        "^export 'dart:async';^",
        '^const int retries = 3;^',
        "^final PreferenceBoolean lastLaunch = PreferenceBoolean(key: 'init.last_launch');^",
        '^void initializeDatabase() {}^',
      ],
    );
  }

  Future<void> test_initializeElsewhere() async {
    // Arrange
    const code = '${ServicesRuleTest.import}@Initialize()\nvoid initializeDatabase() {}\n';

    // Assert
    await assertInFile(file: 'src/database/database_service.dart', code: code, at: <String>['^@Initialize()^']);
  }

  Future<void> test_fixWritesAPrivateFunctionInItsCaller() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        '@Initialize()\n'
        'Future<void> initializeDatabase() async {\n'
        "  print('open');\n"
        '  await _migrate();\n'
        '}\n'
        '\n'
        'Future<void> _migrate() async {\n'
        '  await Future<void>.value();\n'
        "  print('migrated');\n"
        '}\n';
    final unit = await resolve(file: 'init.dart', code: code);

    // Act
    final fixed = await FixRunner(unit).fix(InlineIntoInitialize.new);

    // Assert
    expect(
      fixed,
      '${ServicesRuleTest.import}'
      '@Initialize()\n'
      'Future<void> initializeDatabase() async {\n'
      "  print('open');\n"
      '  await Future<void>.value();\n'
      "  print('migrated');\n"
      '}\n',
    );
  }

  Future<void> test_noFixForAFunctionCalledTwice() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        '@Initialize()\n'
        'void initializeDatabase() {\n'
        '  _migrate();\n'
        '  _migrate();\n'
        '}\n'
        '\n'
        "void _migrate() => print('migrated');\n";
    final unit = await resolve(file: 'init.dart', code: code);

    // Act
    final fixed = await FixRunner(unit).fix(InlineIntoInitialize.new);

    // Assert
    expect(fixed, code);
  }
}
