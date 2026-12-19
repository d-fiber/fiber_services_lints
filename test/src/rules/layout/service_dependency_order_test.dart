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

import 'package:fiber_services_lints/src/fixes/layout/sort_service_dependencies.dart';
import 'package:fiber_services_lints/src/rules/layout/service_dependency_order.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceDependencyOrderTest);
  });
}

@reflectiveTest
final class ServiceDependencyOrderTest extends ServicesRuleTest {
  static const String _file = 'src/sync/sync_service.dart';

  static const String _contracts =
      'abstract interface class TaskService {}\n\n'
      'abstract interface class AuthService {}\n\n'
      'abstract interface class SyncService {}\n\n';

  @override
  void setUp() {
    rule = ServiceDependencyOrder();
    super.setUp();
  }

  /// The file whose `SyncServiceImpl` declares [fields], one per line with a
  /// blank line between them, and the constructor [constructor].
  static String _fileOf({required List<String> fields, required String constructor}) =>
      "${ServicesRuleTest.import}import 'package:clock/clock.dart';\n\n"
      '$_contracts'
      '@Service()\n'
      'final class SyncServiceImpl extends ServiceImpl implements SyncService {\n'
      '${fields.map((field) => '  $field\n').join('\n')}\n'
      '  $constructor\n'
      '}\n';

  Future<void> test_sorted() async {
    // Arrange
    final code = _fileOf(
      fields: <String>['final AuthService _auth;', 'final ClockService _clock;', 'final TaskService _task;'],
      constructor: 'SyncServiceImpl({required this._auth, required this._clock, required this._task});',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_fieldBelowOneOfALaterType() async {
    // Arrange
    final code = _fileOf(
      fields: <String>['final TaskService _task;', 'final ClockService _clock;'],
      constructor: 'SyncServiceImpl({required this._clock, required this._task});',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^_clock^;']);
  }

  Future<void> test_parameterBelowOneOfALaterType() async {
    // Arrange
    final code = _fileOf(
      fields: <String>['final ClockService _clock;', 'final TaskService _task;'],
      constructor: 'SyncServiceImpl({required this._task, required this._clock});',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['this.^_clock^})']);
  }

  Future<void> test_messageNamesTheTypes() async {
    // Arrange
    final code = _fileOf(
      fields: <String>['final TaskService _task;', 'final ClockService _clock;'],
      constructor: 'SyncServiceImpl({required this._clock, required this._task});',
    );

    // Act
    final unit = await resolve(file: _file, code: code);

    // Assert
    expect(
      unit.diagnostics
          .where((diagnostic) => diagnostic.diagnosticCode.type.name == 'LINT')
          .map((diagnostic) => diagnostic.message),
      <String>["'_clock' is a 'ClockService', so it comes above '_task', a 'TaskService'."],
    );
  }

  Future<void> test_fieldsTheConstructorDoesNotSetAreLeftAlone() async {
    // Arrange
    final code = _fileOf(
      fields: <String>['final ClockService _clock;', 'AuthService? _auth;', 'TaskService? _task;'],
      constructor: 'SyncServiceImpl(this._clock);',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_fixSortsTheFieldsAndTheParameters() async {
    // Arrange
    final unit = await resolve(
      file: _file,
      code: _fileOf(
        fields: <String>[
          '/// The tasks.\n  final TaskService _task;',
          'final ClockService _clock;',
          'final AuthService _auth;',
        ],
        constructor: 'SyncServiceImpl({required this._task, required this._auth, required this._clock});',
      ),
    );

    // Act
    final fixed = await FixRunner(unit).fix(SortServiceDependencies.new);

    // Assert
    expect(
      fixed,
      _fileOf(
        fields: <String>[
          'final AuthService _auth;',
          'final ClockService _clock;',
          '/// The tasks.\n  final TaskService _task;',
        ],
        constructor: 'SyncServiceImpl({required this._auth, required this._clock, required this._task});',
      ),
    );
  }
}
