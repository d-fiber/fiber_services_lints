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
import 'package:fiber_services_lints/src/rules/jobs/job_name_format.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(JobNameFormatTest);
  });
}

@reflectiveTest
final class JobNameFormatTest extends ServicesRuleTest {
  static const String _file = 'src/photos/photo_service.dart';

  static String _jobOf({required String name, String className = 'UploadPhoto'}) =>
      "@Job('$name')\nfinal class $className extends JobTask {}\n";

  @override
  void setUp() {
    rule = JobNameFormat();
    super.setUp();
  }

  Future<void> test_snakeCase() async {
    // Assert
    await assertInFile(
      file: _file,
      code: '${ServicesRuleTest.import}${_jobOf(name: 'upload_photo_2')}',
    );
  }

  Future<void> test_camelCase() async {
    // Assert
    await assertInFile(
      file: _file,
      code: '${ServicesRuleTest.import}${_jobOf(name: 'uploadPhoto')}',
      at: <String>["'uploadPhoto'"],
    );
  }

  Future<void> test_startsWithADigit() async {
    // Assert
    await assertInFile(
      file: _file,
      code: '${ServicesRuleTest.import}${_jobOf(name: '2_upload')}',
      at: <String>["'2_upload'"],
    );
  }

  Future<void> test_twiceInAFile() async {
    // Arrange
    final first = _jobOf(name: 'upload');
    final second = _jobOf(name: 'upload', className: 'UploadVideo');
    final code = '${ServicesRuleTest.import}$first\n$second';

    // Assert
    await assertInFile(file: _file, code: code, at: <String>["^'upload'^)\nfinal class UploadVideo"]);
  }

  Future<void> test_fixWritesTheSnakeCase() async {
    // Arrange
    final unit = await resolve(
      file: _file,
      code: '${ServicesRuleTest.import}${_jobOf(name: 'uploadPhoto')}',
    );

    // Act
    final fixed = await FixRunner(unit).fix(WriteNameInSnakeCase.new);

    // Assert
    expect(fixed, '${ServicesRuleTest.import}${_jobOf(name: 'upload_photo')}');
  }

  Future<void> test_fixLeavesANameTwiceInAFile() async {
    // Arrange
    final code =
        '${ServicesRuleTest.import}${_jobOf(name: 'upload')}\n${_jobOf(name: 'upload', className: 'UploadVideo')}';
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(WriteNameInSnakeCase.new);

    // Assert
    expect(fixed, code);
  }
}
