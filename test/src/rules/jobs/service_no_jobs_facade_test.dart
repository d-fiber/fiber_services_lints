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

import 'package:fiber_services_lints/src/fixes/jobs/use_jobs_writer.dart';
import 'package:fiber_services_lints/src/rules/jobs/service_no_jobs_facade.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() => defineReflectiveSuite(() => defineReflectiveTests(ServiceNoJobsFacadeTest));

@reflectiveTest
final class ServiceNoJobsFacadeTest extends ServicesRuleTest {
  static const String _file = 'src/backup/backup_service.dart';

  static String _fileOf(String members) =>
      '${ServicesRuleTest.import}'
      "@Job(name: 'upload_backup')\n"
      'final class UploadBackup extends JobTask {\n'
      '  final String name;\n\n'
      '  const UploadBackup(this.name);\n'
      '}\n\n'
      "@Job(name: 'daily_backup')\n"
      'final class DailyBackup extends JobTask {\n'
      '  const DailyBackup();\n\n'
      '  @override\n'
      '  Duration? get every => const Duration(days: 1);\n'
      '}\n\n'
      'abstract interface class BackupService {}\n\n'
      '@Service()\n'
      'final class BackupServiceImpl extends ServiceImpl implements BackupService {}\n\n'
      'extension on BackupServiceImpl {\n'
      '$members'
      '}\n';

  @override
  void setUp() {
    rule = ServiceNoJobsFacade();
    super.setUp();
  }

  Future<void> test_throughJobs() async {
    // Assert
    await assertInFile(file: _file, code: _fileOf('  Future<bool> stop(JobId id) => jobs.cancel(id);\n'));
  }

  Future<void> test_enqueue() async {
    // Arrange
    final code = _fileOf("  Future<JobId> upload() => Jobs.enqueue(task: const UploadBackup('a'));\n");

    // Assert
    await assertInFile(file: _file, code: code, at: <String>["Jobs.enqueue(task: const UploadBackup('a'))"]);
  }

  Future<void> test_cancelAndPending() async {
    // Arrange
    final code = _fileOf('  Future<bool> stop(JobId id) => Jobs.cancel(id);\n\n  Object get count => Jobs.pending;\n');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['Jobs.cancel(id)', 'Jobs.pending']);
  }

  Future<void> test_outsideOfAService() async {
    // Arrange
    final code = "${_fileOf('')}\nFuture<JobId> helper() => Jobs.enqueue(task: const UploadBackup('a'));\n";

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_fixAddsAJobOfTheFile() async {
    // Arrange
    final code = _fileOf(
      "  Future<JobId> upload(List<JobId> before) => Jobs.enqueue(task: const UploadBackup('a'), after: before);\n",
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(UseJobsWriter.new);

    // Assert
    expect(fixed, contains("=> jobs.backup.uploadBackup.add(task: const UploadBackup('a'), after: before);"));
  }

  Future<void> test_fixCancels() async {
    // Arrange
    final unit = await resolve(file: _file, code: _fileOf('  Future<bool> stop(JobId id) => Jobs.cancel(id);\n'));

    // Act
    final fixed = await FixRunner(unit).fix(UseJobsWriter.new);

    // Assert
    expect(fixed, contains('Future<bool> stop(JobId id) => jobs.cancel(id);'));
  }

  Future<void> test_periodicJobHasNoFix() async {
    // Arrange
    final code = _fileOf('  Future<JobId> daily() => Jobs.enqueue(task: const DailyBackup());\n');
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(UseJobsWriter.new);
    final correction = unit.diagnostics.firstWhere((diagnostic) => diagnostic.diagnosticCode.type.name == 'LINT');

    // Assert
    expect(fixed, code);
    expect(correction.correctionMessage, contains('ask the service of another file to add its own'));
  }
}
