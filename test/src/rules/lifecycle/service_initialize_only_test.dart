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

import 'package:fiber_services_lints/src/rules/lifecycle/service_initialize_only.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() => defineReflectiveSuite(() => defineReflectiveTests(ServiceInitializeOnlyTest));

@reflectiveTest
final class ServiceInitializeOnlyTest extends ServicesRuleTest {
  static const String _file = 'src/analytics/analytics_service.dart';
  static const String _analytika =
      'abstract final class Analytika {\n'
      '  static Future<void> initialize() async {}\n'
      '}\n'
      '\n';

  static String _service({
    String contract = '',
    String members =
        '  const AnalyticsServiceImpl();\n'
        '\n'
        '  @override\n'
        '  Future<void> initialize() => initializeAnalytika();\n',
    String helpers = '  Future<void> initializeAnalytika() => Analytika.initialize();\n',
    String more = '',
  }) =>
      '${ServicesRuleTest.import}'
      '$_analytika'
      'abstract interface class AnalyticsService {$contract}\n'
      '\n'
      '@Service(isInternal: true)\n'
      'final class AnalyticsServiceImpl extends ServiceImpl implements AnalyticsService {\n'
      '$members'
      '}\n'
      '\n'
      'extension on AnalyticsServiceImpl {\n'
      '$helpers'
      '}\n'
      '$more';

  @override
  String get serviceImpl =>
      'import \'dart:async\';\n'
      '\n'
      'abstract base class ServiceImpl {\n'
      '  const ServiceImpl();\n'
      '\n'
      '  Object get log => Object();\n'
      '\n'
      '  Future<void> initialize() async {}\n'
      '}\n';

  @override
  void setUp() {
    rule = ServiceInitializeOnly();
    super.setUp();
  }

  Future<void> test_serviceThatOnlyRunsInitialize() async {
    // Assert
    await assertInFile(file: _file, code: _service(), at: <String>['class ^AnalyticsService^ {}']);
  }

  Future<void> test_initializeWithABlock() async {
    // Arrange
    final code = _service(
      members: '  @override\n  Future<void> initialize() async {\n    await Analytika.initialize();\n  }\n',
      helpers: '',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['class ^AnalyticsService^ {}']);
  }

  Future<void> test_contractWithAMember() async {
    // Arrange
    final code = _service(
      contract: '\n  int count();\n',
      members: '${_service().split('AnalyticsService {\n')[1].split('}\n')[0]}\n  @override\n  int count() => 0;\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_serviceWithAField() async {
    // Arrange
    final code = _service(
      members:
          '  final ObservableBoolean _isReady = ObservableBoolean();\n'
          '\n'
          '  @override\n'
          '  Future<void> initialize() => initializeAnalytika();\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_serviceWithADependency() async {
    // Arrange
    write(
      file: 'src/tasks/task_service.dart',
      code:
          '${ServicesRuleTest.import}'
          'abstract interface class TaskService {}\n'
          '\n'
          '@Service(isInternal: true)\n'
          'final class TaskServiceImpl extends ServiceImpl implements TaskService {}\n',
    );
    final code = _service(
      members:
          '  final TaskService _task;\n'
          '\n'
          '  AnalyticsServiceImpl(this._task);\n'
          '\n'
          '  @override\n'
          '  Future<void> initialize() => initializeAnalytika();\n',
    ).replaceFirst('\n\nabstract final', "\nimport '../tasks/task_service.dart';\n\nabstract final");

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_serviceWithAnotherHook() async {
    // Arrange
    final code = _service(
      members:
          '  @override\n'
          '  Future<void> initialize() => initializeAnalytika();\n'
          '\n'
          '  @override\n'
          '  Object get log => Object();\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_workThatReadsTheService() async {
    // Arrange
    final code = _service(helpers: '  Future<void> initializeAnalytika() async => log.hashCode;\n');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_workThatReadsThis() async {
    // Arrange
    final code = _service(helpers: '  Future<void> initializeAnalytika() async => this.hashCode;\n');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_initializeThatCallsSuper() async {
    // Arrange
    final code = _service(
      members: '  @override\n  Future<void> initialize() async {\n    await super.initialize();\n  }\n',
      helpers: '',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_messageNamesTheHelperReturnedByABlock() async {
    // Arrange
    final code = _service(
      members: '  @override\n  Future<void> initialize() {\n    return initializeAnalytika();\n  }\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final correction = unit.diagnostics.single.correctionMessage;

    // Assert
    expect(correction, startsWith("Write '@Initialize() Future<void> initializeAnalytika()'"));
  }

  Future<void> test_fileWithAJob() async {
    // Arrange
    final code = _service(
      more:
          '\n'
          "@Job(name: 'send')\n"
          'final class SendTask extends JobTask {\n'
          '  const SendTask();\n'
          '}\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_serviceWithoutInitialize() async {
    // Arrange
    final code = _service(members: '', helpers: '');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_messageNamesTheContractAndTheFunction() async {
    // Arrange
    final unit = await resolve(file: _file, code: _service());

    // Act
    final diagnostic = unit.diagnostics.single;

    // Assert
    expect(
      diagnostic.message,
      "'AnalyticsService' has no member and 'AnalyticsServiceImpl' only runs 'initialize()': work done once at start is an "
      "'@Initialize()' function.",
    );
    expect(
      diagnostic.correctionMessage,
      "Write '@Initialize() Future<void> initializeAnalytika()' in 'lib/init.dart' with the work of 'initialize()', remove "
      "'AnalyticsService', 'AnalyticsServiceImpl' and its extension, then run the build.",
    );
  }

  Future<void> test_messageNamesTheFunctionAfterTheContract() async {
    // Arrange
    final code = _service(
      members: '  @override\n  Future<void> initialize() async {\n    Analytika.initialize();\n  }\n',
      helpers: '',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final correction = unit.diagnostics.single.correctionMessage;

    // Assert
    expect(correction, startsWith("Write '@Initialize() void initializeAnalytics()'"));
  }

  Future<void> test_fileWithAnEvent() async {
    // Arrange
    final code = _service(
      more:
          '\n'
          "@Event('analytics_ready')\n"
          'final class AnalyticsReady {\n'
          '  const AnalyticsReady();\n'
          '}\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }
}
