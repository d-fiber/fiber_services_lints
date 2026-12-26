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

import 'package:fiber_services_lints/src/rules/jobs/job_service_scope.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() => defineReflectiveSuite(() => defineReflectiveTests(JobServiceScopeTest));

@reflectiveTest
final class JobServiceScopeTest extends ServicesRuleTest {
  static const String _file = 'src/backup/backup_service.dart';

  static String _fileOf({required String read, String members = ''}) =>
      '${ServicesRuleTest.import}'
      "${read.startsWith('Upload') || members.contains('Send') ? "import '../upload/upload_service.dart';\n\n" : ''}"
      "@Job(name: 'daily_backup')\n"
      'final class DailyBackup extends JobTask {\n'
      '  const DailyBackup();\n\n'
      '  @override\n'
      '  Future<JobOutcome> run(JobContext context) async {\n'
      '    context.service<$read>();\n'
      '    return const JobOutcome.done();\n'
      '  }\n'
      '}\n\n'
      'abstract interface class BackupService {}\n\n'
      '@Service()\n'
      'final class BackupServiceImpl extends ServiceImpl implements BackupService {}\n\n'
      'extension on BackupServiceImpl {\n'
      '$members'
      '}\n';

  @override
  void setUp() {
    rule = JobServiceScope();
    super.setUp();
    write(
      file: 'src/upload/upload_service.dart',
      code:
          '${ServicesRuleTest.import}'
          "@Job(name: 'send_upload')\n"
          'final class SendUpload extends JobTask {\n'
          '  const SendUpload();\n'
          '}\n\n'
          'abstract interface class UploadService {}\n\n'
          '@Service()\n'
          'final class UploadServiceImpl extends ServiceImpl implements UploadService {}\n',
    );
  }

  Future<void> test_serviceOfItsFile() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _fileOf(read: 'BackupService'),
    );
  }

  Future<void> test_anotherService() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _fileOf(read: 'UploadService'),
      at: <String>['context.service<UploadService>()'],
    );
  }

  Future<void> test_correctionNamesTheServiceOfTheFile() async {
    // Arrange
    final unit = await resolve(
      file: _file,
      code: _fileOf(read: 'UploadService'),
    );

    // Act
    final correction = unit.diagnostics.single.correctionMessage;

    // Assert
    expect(correction, "Read 'context.service<BackupService>()', which receives 'UploadService' in its constructor.");
  }

  Future<void> test_serviceBuildsAJobOfAnotherFile() async {
    // Arrange
    final code = _fileOf(read: 'BackupService', members: '  JobTask send() => const SendUpload();\n');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['const SendUpload()']);
  }

  Future<void> test_serviceBuildsItsOwnJob() async {
    // Arrange
    final code = _fileOf(read: 'BackupService', members: '  JobTask daily() => const DailyBackup();\n');

    // Assert
    await assertInFile(file: _file, code: code);
  }
}
