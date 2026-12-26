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

import 'package:fiber_services_lints/src/fixes/jobs/make_periodic_constructor_const.dart';
import 'package:fiber_services_lints/src/rules/jobs/periodic_job_constructor.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() => defineReflectiveSuite(() => defineReflectiveTests(PeriodicJobConstructorTest));

@reflectiveTest
final class PeriodicJobConstructorTest extends ServicesRuleTest {
  static const String _file = 'src/backup/backup_service.dart';

  static String _jobOf({required String constructor, String fields = '', bool isPeriodic = true}) =>
      '${ServicesRuleTest.import}'
      "@Job(name: 'daily_backup')\n"
      'final class DailyBackup extends JobTask {\n'
      '$fields'
      '  $constructor\n'
      '${isPeriodic ? '\n  @override\n  Duration? get every => const Duration(days: 1);\n' : ''}'
      '}\n';

  @override
  void setUp() {
    rule = PeriodicJobConstructor();
    super.setUp();
  }

  Future<void> test_constWithoutParameters() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _jobOf(constructor: 'const DailyBackup();'),
    );
  }

  Future<void> test_notConst() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _jobOf(constructor: 'DailyBackup();'),
      at: <String>['DailyBackup'],
    );
  }

  Future<void> test_withParameters() async {
    // Arrange
    final code = _jobOf(constructor: 'const DailyBackup(this.days);', fields: '  final int days;\n\n');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['DailyBackup']);
  }

  Future<void> test_notPeriodic() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _jobOf(constructor: 'DailyBackup();', isPeriodic: false),
    );
  }

  Future<void> test_inheritedEvery() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        'abstract class Daily extends JobTask {\n'
        '  const Daily();\n\n'
        '  @override\n'
        '  Duration? get every => const Duration(days: 1);\n'
        '}\n\n'
        "@Job(name: 'daily_backup')\n"
        'final class DailyBackup extends Daily {\n'
        '  DailyBackup();\n'
        '}\n';

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^DailyBackup^ extends Daily']);
  }

  Future<void> test_fixMakesItConst() async {
    // Arrange
    final unit = await resolve(
      file: _file,
      code: _jobOf(constructor: 'DailyBackup();'),
    );

    // Act
    final fixed = await FixRunner(unit).fix(MakePeriodicConstructorConst.new);

    // Assert
    expect(fixed, _jobOf(constructor: 'const DailyBackup();'));
  }

  Future<void> test_noFixWithParameters() async {
    // Arrange
    final code = _jobOf(constructor: 'DailyBackup(this.days);', fields: '  final int days;\n\n');
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(MakePeriodicConstructorConst.new);

    // Assert
    expect(fixed, code);
  }
}
