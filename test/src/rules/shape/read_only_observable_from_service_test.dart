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

import 'package:fiber_services_lints/src/fixes/shape/return_read_only_view.dart';
import 'package:fiber_services_lints/src/rules/shape/read_only_observable_from_service.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ReadOnlyObservableFromServiceTest);
  });
}

@reflectiveTest
final class ReadOnlyObservableFromServiceTest extends ServicesRuleTest {
  static const String _file = 'src/cloud/sync_service.dart';

  @override
  void setUp() {
    rule = ReadOnlyObservableFromService();
    super.setUp();
  }

  /// A file whose implementation has [members], below [constants].
  static String _fileOf({required String members, String constants = ''}) =>
      '${ServicesRuleTest.import}$constants'
      'abstract interface class SyncService {\n'
      '  Observable<bool> get isSyncing;\n'
      '}\n\n'
      '@Service()\n'
      'final class SyncServiceImpl extends ServiceImpl implements SyncService {\n'
      '$members'
      '}\n';

  Future<void> test_readOnlyView() async {
    // Arrange
    final code = _fileOf(
      members:
          '  final ObservableBoolean _isSyncing = ObservableBoolean();\n\n'
          '  @override\n'
          '  Observable<bool> get isSyncing => _isSyncing.toObservable();\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_mutableObservable() async {
    // Arrange
    final code = _fileOf(
      members:
          '  final ObservableBoolean _isSyncing = ObservableBoolean();\n\n'
          '  @override\n'
          '  Observable<bool> get isSyncing => _isSyncing;\n',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^_isSyncing^;\n}']);
  }

  Future<void> test_preferenceInAReturn() async {
    // Arrange
    final code = _fileOf(
      constants: "final PreferenceBoolean _isAllowed = PreferenceBoolean(key: 'is_allowed');\n\n",
      members:
          '  @override\n'
          '  Observable<bool> get isSyncing {\n'
          '    return _isAllowed;\n'
          '  }\n',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^_isAllowed^;']);
  }

  Future<void> test_fixReturnsTheView() async {
    // Arrange
    final code = _fileOf(
      members:
          '  final ObservableBoolean _isSyncing = ObservableBoolean();\n\n'
          '  @override\n'
          '  Observable<bool> get isSyncing => _isSyncing;\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(ReturnReadOnlyView.new);

    // Assert
    expect(
      fixed,
      _fileOf(
        members:
            '  final ObservableBoolean _isSyncing = ObservableBoolean();\n\n'
            '  @override\n'
            '  Observable<bool> get isSyncing => _isSyncing.toObservable();\n',
      ),
    );
  }

  Future<void> test_fixWrapsAnExpressionInParentheses() async {
    // Arrange
    final code = _fileOf(
      members:
          '  final ObservableBoolean _isSyncing = ObservableBoolean();\n\n'
          '  @override\n'
          '  Observable<bool> get isSyncing => _isSyncing as ObservableBoolean;\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(ReturnReadOnlyView.new);

    // Assert
    expect(
      fixed,
      _fileOf(
        members:
            '  final ObservableBoolean _isSyncing = ObservableBoolean();\n\n'
            '  @override\n'
            '  Observable<bool> get isSyncing => (_isSyncing as ObservableBoolean).toObservable();\n',
      ),
    );
  }
}
