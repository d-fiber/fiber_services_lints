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

import 'package:fiber_services_lints/src/fixes/shape/use_read_only_observable.dart';
import 'package:fiber_services_lints/src/rules/shape/read_only_observable_in_contract.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ReadOnlyObservableInContractTest);
  });
}

@reflectiveTest
final class ReadOnlyObservableInContractTest extends ServicesRuleTest {
  static const String _file = 'src/cloud/sync_service.dart';

  @override
  void setUp() {
    rule = ReadOnlyObservableInContract();
    super.setUp();
  }

  /// A file whose contract has [members].
  static String _fileOf(String members) =>
      '${ServicesRuleTest.import}abstract interface class SyncService {\n$members}\n\n'
      '@Service()\n'
      'abstract base class SyncServiceImpl extends ServiceImpl implements SyncService {}\n';

  Future<void> test_observable() async {
    // Arrange
    final code = _fileOf('  Observable<bool> get isSyncing;\n');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_mutableObservable() async {
    // Arrange
    final code = _fileOf('  ObservableBoolean get isSyncing;\n');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['ObservableBoolean']);
  }

  Future<void> test_preferenceInAFuture() async {
    // Arrange
    final code = _fileOf('  Future<PreferenceBoolean> isAllowed();\n');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['PreferenceBoolean']);
  }

  Future<void> test_fixDeclaresAnObservable() async {
    // Arrange
    final code = _fileOf('  ObservableObject<List<String>>? get names;\n');
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(UseReadOnlyObservable.new);

    // Assert
    expect(fixed, _fileOf('  Observable<List<String>>? get names;\n'));
  }
}
