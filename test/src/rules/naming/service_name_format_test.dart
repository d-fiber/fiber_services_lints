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

import 'package:fiber_services_lints/src/fixes/naming/write_name_in_snake_case.dart';
import 'package:fiber_services_lints/src/rules/naming/service_name_format.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceNameFormatTest);
  });
}

@reflectiveTest
final class ServiceNameFormatTest extends ServicesRuleTest {
  static const String _file = 'src/settings/preferences_service.dart';

  static String _serviceOf(String annotation) =>
      '${ServicesRuleTest.import}'
      'abstract interface class PreferencesService {}\n'
      '\n'
      '$annotation\n'
      'final class PreferencesServiceImpl extends ServiceImpl implements PreferencesService {}\n';

  @override
  void setUp() {
    rule = ServiceNameFormat();
    super.setUp();
  }

  Future<void> test_snakeCase() async {
    // Assert
    await assertInFile(file: _file, code: _serviceOf("@Service(name: 'shared_prefs')"));
  }

  Future<void> test_withoutName() async {
    // Assert
    await assertInFile(file: _file, code: _serviceOf('@Service()'));
  }

  Future<void> test_camelCase() async {
    // Assert
    await assertInFile(file: _file, code: _serviceOf("@Service(name: 'sharedPrefs')"), at: <String>["'sharedPrefs'"]);
  }

  Future<void> test_reservedWord() async {
    // Assert
    await assertInFile(file: _file, code: _serviceOf("@Service(name: 'switch')"), at: <String>["'switch'"]);
  }

  Future<void> test_messageGivesTheSnakeCase() async {
    // Arrange
    final unit = await resolve(file: _file, code: _serviceOf("@Service(name: 'sharedPrefs')"));

    // Act
    final diagnostic = unit.diagnostics.singleWhere((each) => each.diagnosticCode == ServiceNameFormat.code);

    // Assert
    expect(diagnostic.message, contains("The service name 'sharedPrefs' is not in snake_case starting with a letter"));
    expect(diagnostic.correctionMessage, "Name it in snake_case, starting with a letter, such as 'shared_prefs'.");
  }

  Future<void> test_fixWritesTheSnakeCase() async {
    // Arrange
    final unit = await resolve(file: _file, code: _serviceOf("@Service(name: 'sharedPrefs', isLazy: true)"));

    // Act
    final fixed = await FixRunner(unit).fix(WriteNameInSnakeCase.new);

    // Assert
    expect(fixed, _serviceOf("@Service(name: 'shared_prefs', isLazy: true)"));
  }

  Future<void> test_fixLeavesAReservedWord() async {
    // Arrange
    final unit = await resolve(file: _file, code: _serviceOf("@Service(name: 'switch')"));

    // Act
    final fixed = await FixRunner(unit).fix(WriteNameInSnakeCase.new);

    // Assert
    expect(fixed, _serviceOf("@Service(name: 'switch')"));
  }
}
