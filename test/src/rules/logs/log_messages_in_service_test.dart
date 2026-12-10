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

import 'package:fiber_services_lints/src/rules/logs/log_messages_in_service.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(LogMessagesInServiceTest);
  });
}

@reflectiveTest
final class LogMessagesInServiceTest extends ServicesRuleTest {
  static const String _logs = '''
@LogMessages(tag: 'sync')
abstract final class SyncLogs {
  @InfoLog('Tasks synced.')
  void synced();
}''';

  static const String _contract = '''
abstract interface class SyncService {
  void sync();
}''';

  static const String _service = '''
@Service()
final class SyncServiceImpl extends ServiceImpl implements SyncService {
  @override
  void sync() {}
}''';

  @override
  void setUp() {
    rule = LogMessagesInService();
    super.setUp();
  }

  Future<void> test_inTheFileOfItsService() async {
    // Arrange
    const code = '${ServicesRuleTest.import}$_logs\n\n$_contract\n\n$_service\n';

    // Assert
    await assertInFile(file: 'src/cloud/sync_service.dart', code: code);
  }

  Future<void> test_inTheFileOfAServiceReadAsItself() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}$_logs\n\n'
        '@Service()\n'
        'final class SyncService extends ServiceImpl {}\n';

    // Assert
    await assertInFile(file: 'src/cloud/sync_service.dart', code: code);
  }

  Future<void> test_inAFileOfItsOwn() async {
    // Arrange
    const code = '${ServicesRuleTest.import}$_logs\n';

    // Assert
    await assertInFile(file: 'src/cloud/sync_logs.dart', code: code, at: <String>['SyncLogs']);
  }

  Future<void> test_nextToAContractWithoutService() async {
    // Arrange
    const code = '${ServicesRuleTest.import}$_logs\n\n$_contract\n';

    // Assert
    await assertInFile(file: 'src/cloud/sync_service.dart', code: code, at: <String>['SyncLogs']);
  }

  Future<void> test_everyGroupOfTheFile() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}$_logs\n\n'
        "@LogMessages(tag: 'tasks')\n"
        'abstract final class TaskLogs {}\n';

    // Assert
    await assertInFile(file: 'src/logs.dart', code: code, at: <String>['SyncLogs', 'TaskLogs']);
  }

  Future<void> test_secondGroupOfAServiceFile() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}$_logs\n\n'
        "@LogMessages(tag: 'network')\n"
        'abstract final class NetworkLogs {}\n\n'
        '$_contract\n\n$_service\n';

    // Assert
    await assertInFile(file: 'src/cloud/sync_service.dart', code: code, at: <String>['NetworkLogs']);
  }

  Future<void> test_generatedFile() async {
    // Arrange
    const code = '${ServicesRuleTest.import}$_logs\n';

    // Assert
    await assertInFile(file: 'gen/log/sync_logs.g.dart', code: code);
  }

  Future<void> test_test() async {
    // Arrange
    const code = '${ServicesRuleTest.import}$_logs\n';

    // Assert
    await assertDiagnosticsInFile(newFile('$testPackageRootPath/test/support/sync_logs.dart', code).path, []);
  }
}
