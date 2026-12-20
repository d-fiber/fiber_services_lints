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

import 'package:fiber_services_lints/src/rules/jobs/job_param_needs_default.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(JobParamNeedsDefaultTest);
  });
}

@reflectiveTest
final class JobParamNeedsDefaultTest extends ServicesRuleTest {
  static const String _file = 'src/photos/photo_service.dart';

  static String _jobOf(String parameters) =>
      '${ServicesRuleTest.import}'
      "part '../../gen/jobs/photos/photo_service.g.dart';\n\n"
      "@Job('upload_photo')\n"
      'final class UploadPhoto extends JobTask {\n'
      '  final String path;\n'
      '  final int retries;\n'
      '  final String? note;\n\n'
      '  const UploadPhoto($parameters);\n'
      '}\n';

  @override
  void setUp() {
    rule = JobParamNeedsDefault();
    super.setUp();
  }

  void _writePart({required bool isJobBuilt}) => write(
    file: 'gen/jobs/photos/photo_service.g.dart',
    code:
        "part of '../../../src/photos/photo_service.dart';\n\n"
        '${isJobBuilt ? "UploadPhoto _\$decodeUploadPhoto(Map<String, Object?> params) => UploadPhoto(\n  (params['path'] as String),\n);\n" : ''}',
  );

  Future<void> test_parameterAlreadyBuilt() async {
    // Arrange
    _writePart(isJobBuilt: true);

    // Assert
    await assertInFile(file: _file, code: _jobOf('this.path, {this.retries = 3, this.note}'));
  }

  Future<void> test_newParameterWithoutDefault() async {
    // Arrange
    _writePart(isJobBuilt: true);

    // Assert
    await assertInFile(
      file: _file,
      code: _jobOf('this.path, {required this.retries, this.note}'),
      at: <String>['required this.^retries^'],
    );
  }

  Future<void> test_newJob() async {
    // Arrange
    _writePart(isJobBuilt: false);

    // Assert
    await assertInFile(file: _file, code: _jobOf('this.path, {required this.retries, this.note}'));
  }
}
