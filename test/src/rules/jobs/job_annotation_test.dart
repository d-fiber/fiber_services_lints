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

import 'package:fiber_services_lints/src/fixes/jobs/add_job_annotation.dart';
import 'package:fiber_services_lints/src/rules/jobs/job_annotation.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() => defineReflectiveSuite(() => defineReflectiveTests(JobAnnotationTest));

@reflectiveTest
final class JobAnnotationTest extends ServicesRuleTest {
  static const String _file = 'src/photos/photo_service.dart';
  static const String _job = 'final class UploadPhoto extends JobTask {}\n';

  @override
  void setUp() {
    rule = JobAnnotation();
    super.setUp();
  }

  Future<void> test_annotated() async {
    // Assert
    await assertInFile(file: _file, code: "${ServicesRuleTest.import}@Job(name: 'upload_photo')\n$_job");
  }

  Future<void> test_notAnnotated() async {
    // Assert
    await assertInFile(file: _file, code: '${ServicesRuleTest.import}$_job', at: <String>['UploadPhoto']);
  }

  Future<void> test_abstractBaseOfJobs() async {
    // Assert
    await assertInFile(file: _file, code: '${ServicesRuleTest.import}abstract class PhotoJob extends JobTask {}\n');
  }

  Future<void> test_correctionGivesTheName() async {
    // Arrange
    final unit = await resolve(file: _file, code: '${ServicesRuleTest.import}$_job');

    // Act
    final correction = unit.diagnostics.single.correctionMessage;

    // Assert
    expect(correction, "Annotate it with '@Job(name: 'upload_photo')'.");
  }

  Future<void> test_fixWritesTheAnnotationBelowTheComment() async {
    // Arrange
    const code = '${ServicesRuleTest.import}/// Uploads a photo.\n$_job';
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(AddJobAnnotation.new);

    // Assert
    expect(fixed, code.replaceFirst('final class', "@Job(name: 'upload_photo')\nfinal class"));
  }
}
