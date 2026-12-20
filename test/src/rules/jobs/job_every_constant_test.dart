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

import 'package:fiber_services_lints/src/rules/jobs/job_every_constant.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(JobEveryConstantTest);
  });
}

@reflectiveTest
final class JobEveryConstantTest extends ServicesRuleTest {
  static const String _file = 'src/backup/backup_service.dart';

  static String _jobOf(String every) =>
      '${ServicesRuleTest.import}'
      'const int _hours = 6;\n\n'
      'int hoursNow() => _hours;\n\n'
      "@Job('sync')\n"
      'final class Sync extends JobTask {\n'
      '  const Sync();\n\n'
      '  @override\n'
      '  Duration? get every $every\n'
      '}\n';

  @override
  void setUp() {
    rule = JobEveryConstant();
    super.setUp();
  }

  Future<void> test_constant() async {
    // Assert
    await assertInFile(file: _file, code: _jobOf('=> const Duration(hours: _hours);'));
  }

  Future<void> test_null() async {
    // Assert
    await assertInFile(file: _file, code: _jobOf('=> null;'));
  }

  Future<void> test_notConstant() async {
    // Assert
    await assertInFile(file: _file, code: _jobOf('=> Duration(hours: hoursNow());'), at: <String>['^every^ =>']);
  }

  Future<void> test_zero() async {
    // Assert
    await assertInFile(file: _file, code: _jobOf('=> const Duration(seconds: 0);'), at: <String>['^every^ =>']);
  }

  Future<void> test_negative() async {
    // Assert
    await assertInFile(file: _file, code: _jobOf('=> const Duration(hours: -1);'), at: <String>['^every^ =>']);
  }

  Future<void> test_moreThanAReturn() async {
    // Arrange
    final code = _jobOf("{\n    print('every');\n    return const Duration(hours: 1);\n  }");

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^every^ {']);
  }

  Future<void> test_messageSaysWhy() async {
    // Arrange
    final unit = await resolve(file: _file, code: _jobOf('=> const Duration(seconds: 0);'));

    // Act
    final message = unit.diagnostics.single.message;

    // Assert
    expect(
      message,
      "The 'every' of 'Sync' returns an interval that is not positive: the queue schedules the job from a constant, "
      'positive interval.',
    );
  }
}
