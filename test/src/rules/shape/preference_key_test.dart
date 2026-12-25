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

import 'package:fiber_services_lints/src/analysis/preferences/preference_keys.dart';
import 'package:fiber_services_lints/src/fixes/shape/write_preference_key.dart';
import 'package:fiber_services_lints/src/rules/shape/preference_key.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(PreferenceKeyTest);
  });

  group('PreferenceKeys.snakeCaseOf', () {
    test('writes words in snake_case', () {
      // Act
      final keys = <String?>[
        PreferenceKeys.snakeCaseOf('autoSync'),
        PreferenceKeys.snakeCaseOf('sync count'),
        PreferenceKeys.snakeCaseOf('init.firstLaunch'),
        PreferenceKeys.snakeCaseOf('Last-Synced_At'),
        PreferenceKeys.snakeCaseOf('42'),
      ];

      // Assert
      expect(keys, <String?>['auto_sync', 'sync_count', 'init.first_launch', 'last_synced_at', null]);
    });
  });
}

@reflectiveTest
final class PreferenceKeyTest extends ServicesRuleTest {
  static const String _file = 'src/sync/sync_service.dart';

  static String _preference(String key) =>
      '${ServicesRuleTest.import}final PreferenceBoolean _isAutoSyncOn = PreferenceBoolean(key: $key);\n';

  @override
  void setUp() {
    rule = PreferenceKey();
    super.setUp();
  }

  Future<void> test_snakeCaseLiteral() async {
    // Assert
    await assertInFile(file: _file, code: _preference("'auto_sync'"));
  }

  Future<void> test_initPrefix() async {
    // Assert
    await assertInFile(file: 'init.dart', code: _preference("'init.first_launch'"));
  }

  Future<void> test_constant() async {
    // Arrange
    final code = "${_preference('_key')}\nconst String _key = 'auto_sync';\n";

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['key: ^_key^)']);
  }

  Future<void> test_notSnakeCase() async {
    // Assert
    await assertInFile(file: _file, code: _preference("'autoSync'"), at: <String>["'autoSync'"]);
  }

  Future<void> test_sameKeyTwiceInTheFile() async {
    // Arrange
    final code =
        "${_preference("'auto_sync'")}final PreferenceBoolean _isSyncOn = PreferenceBoolean(key: 'auto_sync');\n";

    // Assert
    await assertInFile(file: _file, code: code, at: <String>["_isSyncOn = PreferenceBoolean(key: ^'auto_sync'^)"]);
  }

  Future<void> test_sameKeyInAnotherFile() async {
    // Arrange
    write(file: 'src/tasks/task_service.dart', code: _preference("'auto_sync'").replaceAll('AutoSync', 'TaskSync'));

    // Assert
    await assertInFile(file: _file, code: _preference("'auto_sync'"), at: <String>["'auto_sync'"]);
  }

  Future<void> test_messageNamesTheOtherFile() async {
    // Arrange
    write(file: 'src/tasks/task_service.dart', code: _preference("'auto_sync'").replaceAll('AutoSync', 'TaskSync'));
    final unit = await resolve(file: _file, code: _preference("'auto_sync'"));

    // Act
    final message = unit.diagnostics
        .singleWhere((diagnostic) => diagnostic.diagnosticCode == PreferenceKey.code)
        .message;

    // Assert
    expect(
      message,
      "'auto_sync' is already the key of '_isTaskSyncOn' in lib/src/tasks/task_service.dart: give each preference its "
      'own key.',
    );
  }

  Future<void> test_messageGivesTheSnakeCase() async {
    // Arrange
    final unit = await resolve(file: _file, code: _preference("'autoSync'"));

    // Act
    final message = unit.diagnostics
        .singleWhere((diagnostic) => diagnostic.diagnosticCode == PreferenceKey.code)
        .message;

    // Assert
    expect(
      message,
      "'autoSync' is not a preference key: write 'auto_sync' (snake_case, with an optional 'init.' prefix).",
    );
  }

  Future<void> test_fixWritesSnakeCase() async {
    // Arrange
    final unit = await resolve(file: _file, code: _preference("'autoSync'"));

    // Act
    final fixed = await FixRunner(unit).fix(WritePreferenceKey.new);

    // Assert
    expect(fixed, _preference("'auto_sync'"));
  }

  Future<void> test_fixLeavesAKeyThatWouldCollide() async {
    // Arrange
    write(file: 'src/tasks/task_service.dart', code: _preference("'auto_sync'").replaceAll('AutoSync', 'TaskSync'));
    final unit = await resolve(file: _file, code: _preference("'autoSync'"));

    // Act
    final fixed = await FixRunner(unit).fix(WritePreferenceKey.new);

    // Assert
    expect(fixed, _preference("'autoSync'"));
  }
}
