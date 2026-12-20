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

import 'package:fiber_services_lints/src/rules/jobs/job_in_service_file.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(JobInServiceFileTest);
  });
}

@reflectiveTest
final class JobInServiceFileTest extends ServicesRuleTest {
  static const String _file = 'src/photos/photo_service.dart';

  static const String _service =
      '${ServicesRuleTest.import}'
      'abstract interface class PhotoService {}\n'
      '\n'
      '@Service()\n'
      'final class PhotoServiceImpl extends ServiceImpl implements PhotoService {}\n'
      '\n';

  static const String _job = "@Job('upload_photo')\nfinal class UploadPhoto extends JobTask {}\n";

  @override
  void setUp() {
    rule = JobInServiceFile();
    super.setUp();
  }

  Future<void> test_enqueuedByItsService() async {
    // Arrange
    const code = '${_service}extension on PhotoServiceImpl {\n  UploadPhoto taskOf() => UploadPhoto();\n}\n\n$_job';

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_periodicReadingItsService() async {
    // Arrange
    const code =
        "${_service}@Job('clean_photos')\nfinal class CleanPhotos extends JobTask {\n  const CleanPhotos();\n\n"
        '  @override\n  Duration? get every => const Duration(days: 1);\n\n'
        '  @override\n  Future<JobOutcome> run(JobContext context) async {\n'
        '    context.service<PhotoService>();\n    return const JobOutcome.done();\n  }\n}\n';

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_notEnqueuedInItsFile() async {
    // Assert
    await assertInFile(file: _file, code: '$_service$_job', at: <String>['UploadPhoto']);
  }

  Future<void> test_fileWithoutService() async {
    // Assert
    await assertInFile(
      file: 'src/jobs/upload_photo.dart',
      code: '${ServicesRuleTest.import}$_job',
      at: <String>['UploadPhoto'],
    );
  }

  Future<void> test_messageSaysWhere() async {
    // Arrange
    final unit = await resolve(file: 'src/jobs/upload_photo.dart', code: '${ServicesRuleTest.import}$_job');

    // Act
    final message = unit.diagnostics.single.message;

    // Assert
    expect(
      message,
      "'UploadPhoto' is declared in a file without service: a job is declared in the file of the service that "
      'adds it, above its contract.',
    );
  }
}
