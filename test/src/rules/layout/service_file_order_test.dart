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

import 'package:fiber_services_lints/src/fixes/layout/move_up_in_service_file.dart';
import 'package:fiber_services_lints/src/rules/layout/service_file_order.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceFileOrderTest);
  });
}

@reflectiveTest
final class ServiceFileOrderTest extends ServicesRuleTest {
  static const String _file = 'src/cloud/sync_service.dart';

  static const String _timeout = 'const Duration _timeout = Duration(seconds: 10);';

  static const String _retries = 'final int _retries = 3;';

  static const String _logs = '''
/// What the sync writes.
@Log(tag: 'sync')
abstract final class SyncLogs {
  @InfoLog('Tasks synced.')
  void synced();
}''';

  static const String _analytics = '''
/// What the sync sends to the analytics.
@Analytics(tag: 'sync')
abstract final class SyncAnalytics {
  @Track()
  void synced();
}''';

  static const String _upload = '''
/// Sends the tasks.
@Job('upload_tasks')
final class UploadTasks extends JobTask {
  const UploadTasks();
}''';

  static const String _clean = '''
@Job('clean_tasks')
final class CleanTasks extends JobTask {
  const CleanTasks();
}''';

  static const String _contract = '''
/// What the app reads of the sync.
abstract interface class SyncService {
  void sync();
}''';

  static const String _impl = '''
@Service()
final class SyncServiceImpl extends ServiceImpl implements SyncService {
  @override
  void sync() => print('\$_timeout \$_retries');
}''';

  static const String _local = '''
@Service()
final class LocalSyncServiceImpl extends ServiceImpl implements SyncService {
  @override
  void sync() {}
}''';

  static const String _helpers = 'extension on SyncServiceImpl {\n  void reload() {}\n}';

  static const String _shortcuts = 'extension SyncShortcutsExtension on SyncService {\n  void syncNow() => sync();\n}';

  @override
  void setUp() {
    rule = ServiceFileOrder();
    super.setUp();
  }

  /// The file of [parts], each separated by a blank line.
  static String _fileOf(List<String> parts) => '${ServicesRuleTest.import}${parts.join('\n\n')}\n';

  Future<void> test_inOrder() async {
    // Arrange
    final code = _fileOf(<String>[_timeout, _retries, _logs, _contract, _impl, _local]);

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_inOrderWithoutLogs() async {
    // Arrange
    final code = _fileOf(<String>[_timeout, _retries, _contract, _impl]);

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_otherDeclarationsAnywhere() async {
    // Arrange
    final code = _fileOf(<String>[
      _timeout,
      'enum SyncStep { send }',
      _retries,
      _logs,
      'var counter = 0;',
      _contract,
      _impl,
    ]);

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_extensionsLast() async {
    // Arrange
    final code = _fileOf(<String>[
      _timeout,
      _retries,
      _contract,
      _impl,
      _helpers,
      _shortcuts,
      'enum SyncStep { send }',
    ]);

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_extensionBetweenTheContractAndItsImplementation() async {
    // Arrange
    final code = _fileOf(<String>[_timeout, _retries, _contract, _shortcuts, _impl, _helpers]);

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['class ^SyncServiceImpl^ extends']);
  }

  Future<void> test_declarationBetweenTheContractAndItsImplementation() async {
    // Arrange
    final code = _fileOf(<String>[_timeout, _retries, _contract, 'enum SyncStep { send }', _impl]);

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['class ^SyncServiceImpl^ extends']);
  }

  Future<void> test_helpersBelowEveryImplementation() async {
    // Arrange
    final code = _fileOf(<String>[_timeout, _retries, _contract, _impl, _local, _helpers]);

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_fixMovesTheImplementationBelowItsContract() async {
    // Arrange
    final code = _fileOf(<String>[_timeout, _retries, _contract, _shortcuts, _impl, _helpers]);
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(MoveUpInServiceFile.new);

    // Assert
    expect(fixed, _fileOf(<String>[_timeout, _retries, _contract, _impl, _shortcuts, _helpers]));
  }

  Future<void> test_implementationAboveItsContract() async {
    // Arrange
    final code = _fileOf(<String>[_timeout, _retries, _impl, _contract]);

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['class ^SyncService^ {']);
  }

  Future<void> test_inOrderWithAnalytics() async {
    // Arrange
    final code = _fileOf(<String>[_timeout, _retries, _logs, _analytics, _upload, _contract, _impl]);

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_analyticsAboveTheLogs() async {
    // Arrange
    final code = _fileOf(<String>[_timeout, _retries, _analytics, _logs, _contract, _impl]);

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^SyncLogs^ {']);
  }

  Future<void> test_analyticsBelowAJob() async {
    // Arrange
    final code = _fileOf(<String>[_timeout, _retries, _logs, _upload, _analytics, _contract, _impl]);

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^SyncAnalytics^ {']);
  }

  Future<void> test_logsBelowTheContract() async {
    // Arrange
    final code = _fileOf(<String>[_timeout, _retries, _contract, _logs, _impl]);

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['SyncLogs']);
  }

  Future<void> test_constantsBelowTheLogs() async {
    // Arrange
    final code = _fileOf(<String>[_logs, _timeout, _contract, _retries, _impl]);

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^_timeout^ =', '^_retries^ =']);
  }

  Future<void> test_constantsBelowTheContractWithoutLogs() async {
    // Arrange
    final code = _fileOf(<String>[_contract, _timeout, _retries, _impl]);

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^_timeout^ =', '^_retries^ =']);
  }

  Future<void> test_fileWithoutService() async {
    // Arrange
    final code = _fileOf(<String>[_contract, _logs, _timeout]);

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_generatedFile() async {
    // Arrange
    final code = _fileOf(<String>[_impl, _contract, _timeout, _retries]);

    // Assert
    await assertInFile(file: 'gen/sync.g.dart', code: code);
  }

  Future<void> test_fixMovesTheContractAboveItsImplementations() async {
    // Arrange
    final code = _fileOf(<String>[_timeout, _retries, _impl, _local, _contract]);
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(MoveUpInServiceFile.new);

    // Assert
    expect(fixed, _fileOf(<String>[_timeout, _retries, _contract, _impl, _local]));
  }

  Future<void> test_fixMovesTheLogsAboveTheContract() async {
    // Arrange
    final code = _fileOf(<String>[_timeout, _retries, _contract, _impl, _logs]);
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(MoveUpInServiceFile.new);

    // Assert
    expect(fixed, _fileOf(<String>[_timeout, _retries, _logs, _contract, _impl]));
  }

  Future<void> test_fixKeepsTheOrderOfTheConstants() async {
    // Arrange
    final code = _fileOf(<String>[_timeout, _logs, _retries, _contract, _impl]);
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(MoveUpInServiceFile.new);

    // Assert
    expect(fixed, _fileOf(<String>[_timeout, _retries, _logs, _contract, _impl]));
  }

  Future<void> test_inOrderWithJobs() async {
    // Arrange
    final code = _fileOf(<String>[_timeout, _retries, _logs, _upload, _clean, _contract, _impl, _helpers]);

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_jobBelowTheExtension() async {
    // Arrange
    final code = _fileOf(<String>[_timeout, _retries, _logs, _contract, _impl, _helpers, _upload]);

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['class ^UploadTasks^ extends']);
  }

  Future<void> test_jobAboveTheLogs() async {
    // Arrange
    final code = _fileOf(<String>[_timeout, _retries, _upload, _logs, _contract, _impl]);

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['SyncLogs']);
  }

  Future<void> test_constantBelowAJob() async {
    // Arrange
    final code = _fileOf(<String>[_upload, _timeout, _retries, _contract, _impl]);

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^_timeout^ =', '^_retries^ =']);
  }

  Future<void> test_fixMovesTheJobsAboveTheContractInTheirOrder() async {
    // Arrange
    final code = _fileOf(<String>[_timeout, _retries, _logs, _contract, _impl, _helpers, _upload, _clean]);
    final unit = await resolve(file: _file, code: code);

    // Act
    final once = await FixRunner(unit).fix(MoveUpInServiceFile.new);
    final twice = await FixRunner(await resolve(file: _file, code: once)).fix(MoveUpInServiceFile.new);

    // Assert
    expect(twice, _fileOf(<String>[_timeout, _retries, _logs, _upload, _clean, _contract, _impl, _helpers]));
  }

  static const String _synced = '''
/// Tells that the tasks are synced.
@Event('tasks_synced')
final class TasksSynced {
  const TasksSynced();
}''';

  Future<void> test_eventsAfterTheJobsAndBeforeTheContract() async {
    // Arrange
    final code = _fileOf(<String>[_timeout, _retries, _logs, _upload, _synced, _contract, _impl]);

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_eventBelowTheContract() async {
    // Arrange
    final code = _fileOf(<String>[_timeout, _retries, _logs, _contract, _impl, _synced]);

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['class ^TasksSynced^ {']);
  }

  Future<void> test_eventAboveAJob() async {
    // Arrange
    final code = _fileOf(<String>[_timeout, _retries, _logs, _synced, _upload, _contract, _impl]);

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['class ^UploadTasks^ extends']);
  }
}
