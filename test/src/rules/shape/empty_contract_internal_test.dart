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

import 'package:fiber_services_lints/src/fixes/shape/make_service_internal.dart';
import 'package:fiber_services_lints/src/rules/shape/empty_contract_internal.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(EmptyContractInternalTest);
  });
}

@reflectiveTest
final class EmptyContractInternalTest extends ServicesRuleTest {
  static const String _file = 'src/analytics/analytics_service.dart';

  @override
  void setUp() {
    rule = EmptyContractInternal();
    super.setUp();
  }

  /// A file whose service has the annotation [annotation] and whose
  /// contract has [members].
  static String _fileOf({required String annotation, String members = ''}) =>
      '${ServicesRuleTest.import}abstract interface class AnalyticsService {\n$members}\n\n'
      '$annotation\n'
      'final class AnalyticsServiceImpl extends ServiceImpl implements AnalyticsService {}\n';

  Future<void> test_internal() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _fileOf(annotation: '@Service(isInternal: true)'),
    );
  }

  Future<void> test_contractWithMembers() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _fileOf(annotation: '@Service()', members: '  void track();\n').replaceFirst(
        'ServiceImpl implements AnalyticsService {}',
        'ServiceImpl implements AnalyticsService {\n  @override\n  void track() {}\n}',
      ),
    );
  }

  Future<void> test_notInternal() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _fileOf(annotation: '@Service()'),
      at: <String>['@Service()'],
    );
  }

  Future<void> test_fixAddsInternal() async {
    // Arrange
    final unit = await resolve(
      file: _file,
      code: _fileOf(annotation: '@Service()'),
    );

    // Act
    final fixed = await FixRunner(unit).fix(MakeServiceInternal.new);

    // Assert
    expect(fixed, _fileOf(annotation: '@Service(isInternal: true)'));
  }

  Future<void> test_fixReplacesInternalFalse() async {
    // Arrange
    final unit = await resolve(
      file: _file,
      code: _fileOf(annotation: '@Service(isLazy: true, isInternal: false)'),
    );

    // Act
    final fixed = await FixRunner(unit).fix(MakeServiceInternal.new);

    // Assert
    expect(fixed, _fileOf(annotation: '@Service(isLazy: true, isInternal: true)'));
  }

  Future<void> test_fixAppendsInternal() async {
    // Arrange
    final unit = await resolve(
      file: _file,
      code: _fileOf(annotation: '@Service(isLazy: true)'),
    );

    // Act
    final fixed = await FixRunner(unit).fix(MakeServiceInternal.new);

    // Assert
    expect(fixed, _fileOf(annotation: '@Service(isLazy: true, isInternal: true)'));
  }
}
