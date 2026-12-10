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

import 'package:fiber_services_lints/src/fixes/shape/use_observable_in_contract.dart';
import 'package:fiber_services_lints/src/rules/shape/observable_in_contract.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ObservableInContractTest);
  });
}

@reflectiveTest
final class ObservableInContractTest extends ServicesRuleTest {
  static const String _file = 'src/clock/clock_service.dart';

  static const String _impl =
      '\n'
      '@Service()\n'
      'abstract base class ClockServiceImpl extends ServiceImpl implements ClockService {}\n';

  @override
  void setUp() {
    rule = ObservableInContract();
    super.setUp();
  }

  /// A file whose contract has [members].
  static String _fileOf(String members) =>
      '${ServicesRuleTest.import}abstract interface class ClockService {\n$members}\n$_impl';

  Future<void> test_valueAlone() async {
    // Arrange
    final code = _fileOf('  bool get isInit;\n');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_streamAlone() async {
    // Arrange
    final code = _fileOf('  Stream<void> get clockChanges;\n');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_valueAndStream() async {
    // Arrange
    final code = _fileOf('  bool get isInit;\n\n  Stream<bool> get isInitStream;\n');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['isInitStream']);
  }

  Future<void> test_valueAndChanges() async {
    // Arrange
    final code = _fileOf('  int get count;\n\n  Stream<int> get countChanges;\n');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['countChanges']);
  }

  Future<void> test_valueAndOnChanged() async {
    // Arrange
    final code = _fileOf('  int get count;\n\n  Stream<int> get onCountChanged;\n');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['onCountChanged']);
  }

  Future<void> test_valueAndWatch() async {
    // Arrange
    final code = _fileOf('  int get count;\n\n  Stream<int> watchCount();\n');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['watchCount']);
  }

  Future<void> test_streamOfAnotherType() async {
    // Arrange
    final code = _fileOf('  int get count;\n\n  Stream<String> get countStream;\n');

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_classThatIsNotAContract() async {
    // Arrange
    const code =
        'abstract interface class ClockSource {\n'
        '  bool get isInit;\n'
        '\n'
        '  Stream<bool> get isInitStream;\n'
        '}\n';

    // Assert
    await assertInFile(file: 'src/clock/clock_source.dart', code: code);
  }

  Future<void> test_fixGivesOneObservable() async {
    // Arrange
    final code = _fileOf(
      '  /// Whether it started.\n  bool get isInit;\n\n  /// Each change.\n  Stream<bool> get isInitStream;\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(UseObservableInContract.new);

    // Assert
    expect(fixed, _fileOf('  /// Whether it started.\n  Observable<bool> get isInit;\n'));
  }
}
