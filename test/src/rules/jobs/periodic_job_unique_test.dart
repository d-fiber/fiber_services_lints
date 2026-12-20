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

import 'package:fiber_services_lints/src/fixes/jobs/delete_unique_getter.dart';
import 'package:fiber_services_lints/src/rules/jobs/periodic_job_unique.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(PeriodicJobUniqueTest);
  });
}

@reflectiveTest
final class PeriodicJobUniqueTest extends ServicesRuleTest {
  static const String _file = 'src/backup/backup_service.dart';

  static const String _every = '\n  @override\n  Duration? get every => const Duration(days: 1);\n';

  static const String _unique = '\n  /// The key.\n  @override\n  JobKey? get unique => const JobKey(\'backup\');\n';

  static String _jobOf({required String members}) =>
      '${ServicesRuleTest.import}'
      "@Job('daily_backup')\n"
      'final class DailyBackup extends JobTask {\n'
      '  const DailyBackup();\n'
      '$members'
      '}\n';

  @override
  void setUp() {
    rule = PeriodicJobUnique();
    super.setUp();
  }

  Future<void> test_periodicWithoutUnique() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _jobOf(members: _every),
    );
  }

  Future<void> test_periodicWithUnique() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _jobOf(members: '$_every$_unique'),
      at: <String>['^unique^ =>'],
    );
  }

  Future<void> test_uniqueOfAJobAddedByAService() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _jobOf(members: _unique),
    );
  }

  Future<void> test_fixDeletesTheGetter() async {
    // Arrange
    final unit = await resolve(
      file: _file,
      code: _jobOf(members: '$_every$_unique'),
    );

    // Act
    final fixed = await FixRunner(unit).fix(DeleteUniqueGetter.new);

    // Assert
    expect(fixed, _jobOf(members: _every));
  }
}
