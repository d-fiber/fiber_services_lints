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

import 'package:fiber_services_lints/src/rules/shape/private_service_dependencies.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(PrivateServiceDependenciesTest);
  });
}

@reflectiveTest
final class PrivateServiceDependenciesTest extends ServicesRuleTest {
  static const String _file = 'src/cloud/sync_service.dart';

  static const String _contracts =
      '${ServicesRuleTest.import}'
      'abstract interface class TaskService {}\n'
      '\n'
      'abstract interface class ClockService {}\n'
      '\n'
      'abstract interface class SyncService {\n'
      '  int get count;\n'
      '}\n'
      '\n';

  @override
  void setUp() {
    rule = PrivateServiceDependencies();
    super.setUp();
  }

  Future<void> test_onePrivateDependency() async {
    // Arrange
    const code =
        '$_contracts'
        '@Service()\n'
        'final class SyncServiceImpl extends ServiceImpl implements SyncService {\n'
        '  static const int _step = 1;\n'
        '  final TaskService _tasks;\n'
        '\n'
        '  const SyncServiceImpl(this._tasks);\n'
        '\n'
        '  @override\n'
        '  int get count => _step + _tasks.hashCode;\n'
        '}\n';

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_twoPrivateNamedDependencies() async {
    // Arrange
    const code =
        '$_contracts'
        '@Service()\n'
        'final class SyncServiceImpl extends ServiceImpl implements SyncService {\n'
        '  final TaskService _tasks;\n'
        '  final ClockService _clock;\n'
        '\n'
        '  const SyncServiceImpl({required this._tasks, required this._clock});\n'
        '\n'
        '  @override\n'
        '  int get count => _tasks.hashCode + _clock.hashCode;\n'
        '}\n';

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_overrideField() async {
    // Arrange
    const code =
        '$_contracts'
        '@Service()\n'
        'final class SyncServiceImpl extends ServiceImpl implements SyncService {\n'
        '  @override\n'
        '  final int count = 0;\n'
        '}\n';

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_publicField() async {
    // Arrange
    const code =
        '$_contracts'
        '@Service()\n'
        'final class SyncServiceImpl extends ServiceImpl implements SyncService {\n'
        '  final TaskService tasks;\n'
        '\n'
        '  const SyncServiceImpl(this.tasks);\n'
        '\n'
        '  @override\n'
        '  int get count => tasks.hashCode;\n'
        '}\n';

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['TaskService ^tasks^;', 'this.^tasks^)']);
  }

  Future<void> test_publicStateAndSubscription() async {
    // Arrange
    const code =
        "import 'dart:async';\n\n"
        '$_contracts'
        '@Service()\n'
        'final class SyncServiceImpl extends ServiceImpl implements SyncService {\n'
        '  bool isRunning = false;\n'
        '  StreamSubscription<int>? countSub;\n'
        '\n'
        '  @override\n'
        '  int get count => 0;\n'
        '}\n';

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^isRunning^']);
  }

  Future<void> test_parameterThatIsNotAField() async {
    // Arrange
    const code =
        '$_contracts'
        '@Service()\n'
        'final class SyncServiceImpl extends ServiceImpl implements SyncService {\n'
        '  final TaskService _tasks;\n'
        '\n'
        '  SyncServiceImpl(TaskService tasks) : _tasks = tasks;\n'
        '\n'
        '  @override\n'
        '  int get count => _tasks.hashCode;\n'
        '}\n';

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['TaskService ^tasks^)']);
  }

  Future<void> test_notAService() async {
    // Arrange
    const code = 'final class Task {\n  final String title;\n\n  const Task(this.title);\n}\n';

    // Assert
    await assertInFile(file: 'src/tasks/task.dart', code: code);
  }
}
