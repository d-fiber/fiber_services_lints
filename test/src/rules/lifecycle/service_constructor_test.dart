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

import 'package:fiber_services_lints/src/fixes/lifecycle/delete_service_constructor.dart';
import 'package:fiber_services_lints/src/rules/lifecycle/service_constructor.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceConstructorTest);
  });
}

@reflectiveTest
final class ServiceConstructorTest extends ServicesRuleTest {
  static const String _file = 'src/clock/clock_service.dart';

  static String _service(String members) =>
      '${ServicesRuleTest.import}'
      'abstract interface class ClockService {}\n'
      '\n'
      '@Service()\n'
      'final class ClockServiceImpl extends ServiceImpl implements ClockService {\n'
      '$members'
      '}\n';

  @override
  void setUp() {
    rule = ServiceConstructor();
    super.setUp();
  }

  Future<void> test_noConstructor() async {
    // Assert
    await assertInFile(file: _file, code: _service(''));
  }

  Future<void> test_constructorWithADependency() async {
    // Arrange
    write(file: 'src/sync/sync_service.dart', code: 'abstract interface class SyncService {}\n');
    final code = _service('  final SyncService _sync;\n\n  ClockServiceImpl(this._sync);\n')
        .replaceFirst('\n\nabstract', "\nimport '../sync/sync_service.dart';\n\nabstract");

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_emptyConstructor() async {
    // Assert
    await assertInFile(file: _file, code: _service('  ClockServiceImpl();\n'), at: <String>['  ^ClockServiceImpl^();']);
  }

  Future<void> test_constConstructor() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _service('  const ClockServiceImpl();\n'),
      at: <String>['const ^ClockServiceImpl^();'],
    );
  }

  Future<void> test_messageNamesTheConstructor() async {
    // Arrange
    final unit = await resolve(file: _file, code: _service('  ClockServiceImpl();\n'));

    // Act
    final message = unit.diagnostics.single.message;

    // Assert
    expect(message, "'ClockServiceImpl()' receives no service: a service without dependency declares no constructor.");
  }

  Future<void> test_fixDeletesTheOnlyMember() async {
    // Arrange
    final unit = await resolve(file: _file, code: _service('  /// Creates the clock.\n  const ClockServiceImpl();\n'));

    // Act
    final fixed = await FixRunner(unit).fix(DeleteServiceConstructor.new);

    // Assert
    expect(fixed, _service('').replaceFirst('ClockService {\n}', 'ClockService {}'));
  }

  Future<void> test_fixDeletesTheConstructorBeforeAField() async {
    // Arrange
    final unit = await resolve(file: _file, code: _service('  ClockServiceImpl();\n\n  int _ticks = 0;\n'));

    // Act
    final fixed = await FixRunner(unit).fix(DeleteServiceConstructor.new);

    // Assert
    expect(fixed, _service('  int _ticks = 0;\n'));
  }

  Future<void> test_fixDeletesTheConstructorAfterAField() async {
    // Arrange
    final unit = await resolve(file: _file, code: _service('  int _ticks = 0;\n\n  ClockServiceImpl();\n'));

    // Act
    final fixed = await FixRunner(unit).fix(DeleteServiceConstructor.new);

    // Assert
    expect(fixed, _service('  int _ticks = 0;\n'));
  }

  Future<void> test_fixKeepsAConstructorThatWorks() async {
    // Arrange
    final code = _service('  int _ticks = 0;\n\n  ClockServiceImpl() {\n    _ticks = 1;\n  }\n');
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(DeleteServiceConstructor.new);

    // Assert
    expect(fixed, code);
  }

  Future<void> test_fixRemovesConstFromTheCalls() async {
    // Arrange
    final code = _service('  const ClockServiceImpl();\n');
    const user = "import 'clock_service.dart';\n\nfinal ClockServiceImpl clock = const ClockServiceImpl();\n";
    write(file: 'src/clock/clock_user.dart', code: user);
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fixIn(
      factory: DeleteServiceConstructor.new,
      path: '$testPackageLibPath/src/clock/clock_user.dart',
      content: user,
    );

    // Assert
    expect(fixed, user.replaceFirst('const ClockServiceImpl()', 'ClockServiceImpl()'));
  }

  Future<void> test_fixKeepsAConstructorCalledInAConstContext() async {
    // Arrange
    final code = _service('  const ClockServiceImpl();\n');
    write(
      file: 'src/clock/clock_user.dart',
      code: "import 'clock_service.dart';\n\nconst List<ClockServiceImpl> clocks = [ClockServiceImpl()];\n",
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(DeleteServiceConstructor.new);

    // Assert
    expect(fixed, code);
  }
}
