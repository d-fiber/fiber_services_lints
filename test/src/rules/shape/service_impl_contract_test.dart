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

import 'package:fiber_services_lints/src/rules/shape/service_impl_contract.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceImplContractTest);
  });
}

@reflectiveTest
final class ServiceImplContractTest extends ServicesRuleTest {
  static const String _file = 'src/clock/clock_service.dart';

  @override
  void setUp() {
    rule = ServiceImplContract();
    super.setUp();
  }

  Future<void> test_extendsServiceImplAndImplementsItsContract() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        'abstract interface class ClockService {}\n'
        '\n'
        '@Service(isInternal: true)\n'
        'final class ClockServiceImpl extends ServiceImpl implements ClockService {\n'
        '  const ClockServiceImpl();\n'
        '}\n';

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_noContract() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        '@Service()\n'
        'final class AnalyticsService extends ServiceImpl {}\n';

    // Assert
    await assertInFile(file: 'src/analytics/analytics_service.dart', code: code, at: <String>['AnalyticsService']);
  }

  Future<void> test_twoInterfaces() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        'abstract interface class ClockService {}\n'
        '\n'
        'abstract interface class Ticker {}\n'
        '\n'
        '@Service()\n'
        'final class ClockServiceImpl extends ServiceImpl implements ClockService, Ticker {}\n';

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['ClockServiceImpl']);
  }

  Future<void> test_implementsServiceImpl() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        'abstract class ClockService {}\n'
        '\n'
        '@Service()\n'
        'final class ClockServiceImpl extends ClockService implements ServiceImpl {\n'
        '  @override\n'
        '  Future<void> init() async {}\n'
        '\n'
        '  @override\n'
        '  void dispose() {}\n'
        '}\n';

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['ClockServiceImpl']);
  }

  Future<void> test_notAService() async {
    // Arrange
    const code = 'abstract interface class ClockService {}\n\nfinal class FakeClock implements ClockService {}\n';

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_test() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        '@Service()\n'
        'final class AnalyticsService extends ServiceImpl {}\n';

    // Assert
    await assertDiagnosticsInFile(newFile('$testPackageRootPath/test/analytics_test.dart', code).path, []);
  }

  Future<void> test_twoInterfacesAreNamed() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        'abstract interface class ClockService {}\n'
        '\n'
        'abstract interface class Ticker {}\n'
        '\n'
        '@Service()\n'
        'final class ClockServiceImpl extends ServiceImpl implements ClockService, Ticker {}\n';

    // Act
    final unit = await resolve(file: _file, code: code);

    // Assert
    expect(
      unit.diagnostics.map((diagnostic) => diagnostic.message),
      contains(contains("it implements 'ClockService' and 'Ticker', so none is its contract")),
    );
  }
}
