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

import 'package:fiber_services_lints/src/fixes/naming/rename_service_impl.dart';
import 'package:fiber_services_lints/src/rules/naming/service_impl_name.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceImplNameTest);
  });
}

@reflectiveTest
final class ServiceImplNameTest extends ServicesRuleTest {
  static const String _file = 'src/clock/clock_service.dart';

  static const String _contract = 'abstract interface class ClockService {}\n\n';

  @override
  void setUp() {
    rule = ServiceImplName();
    super.setUp();
  }

  Future<void> test_namedAfterItsContract() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}$_contract'
        '@Service(isInternal: true)\n'
        'final class ClockServiceImpl extends ServiceImpl implements ClockService {\n'
        '  const ClockServiceImpl();\n'
        '}\n';

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_namedOtherwise() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}$_contract'
        '@Service(isInternal: true)\n'
        'final class SystemClockService extends ServiceImpl implements ClockService {}\n';

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['SystemClockService']);
  }

  Future<void> test_secondImplementation() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}$_contract'
        '@Service()\n'
        'final class ClockServiceImpl extends ServiceImpl implements ClockService {}\n'
        '\n'
        '@Service()\n'
        'final class LocalClockService extends ServiceImpl implements ClockService {}\n';

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['LocalClockService']);
  }

  Future<void> test_contractOfAnotherPackage() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        "import 'package:clock/clock.dart';\n\n"
        '@Service()\n'
        'final class SystemClock extends ServiceImpl implements ClockService {\n'
        '  @override\n'
        '  DateTime now() => DateTime.now();\n'
        '}\n';

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^SystemClock^ ']);
  }

  Future<void> test_serviceWithoutContract() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        '@Service()\n'
        'final class AnalyticsService extends ServiceImpl {}\n';

    // Assert
    await assertInFile(file: 'src/analytics/analytics_service.dart', code: code);
  }

  Future<void> test_fixRenamesTheClassAndItsConstructor() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}$_contract'
        '@Service(isInternal: true)\n'
        'final class SystemClockService extends ServiceImpl implements ClockService {\n'
        '  const SystemClockService();\n'
        '\n'
        '  static const SystemClockService instance = SystemClockService();\n'
        '}\n';
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(RenameServiceImpl.new);

    // Assert
    expect(fixed, code.replaceAll('SystemClockService', 'ClockServiceImpl'));
  }

  Future<void> test_fixLeavesASecondImplementation() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}$_contract'
        '@Service()\n'
        'final class ClockServiceImpl extends ServiceImpl implements ClockService {}\n'
        '\n'
        '@Service()\n'
        'final class LocalClockService extends ServiceImpl implements ClockService {}\n';
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(RenameServiceImpl.new);

    // Assert
    expect(fixed, code);
  }
}
