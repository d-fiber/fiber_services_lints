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

import 'package:fiber_services_lints/src/fixes/naming/add_service_suffix.dart';
import 'package:fiber_services_lints/src/rules/naming/service_name_suffix.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceNameSuffixTest);
  });
}

@reflectiveTest
final class ServiceNameSuffixTest extends ServicesRuleTest {
  @override
  void setUp() {
    rule = ServiceNameSuffix();
    super.setUp();
  }

  Future<void> test_contractWithTheSuffix() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        'abstract interface class ClockService {}\n'
        '\n'
        '@Service()\n'
        'final class SystemClock extends ServiceImpl implements ClockService {}\n';

    // Assert
    await assertInFile(file: 'src/clock/clock_service.dart', code: code);
  }

  Future<void> test_contractWithoutTheSuffix() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        'abstract interface class Clock {}\n'
        '\n'
        '@Service()\n'
        'final class SystemClock extends ServiceImpl implements Clock {}\n'
        '\n'
        '@Service()\n'
        'final class LocalClock extends ServiceImpl implements Clock {}\n';

    // Assert
    await assertInFile(file: 'src/clock/clock_service.dart', code: code, at: <String>['Clock']);
  }

  Future<void> test_serviceReadAsItselfWithoutTheSuffix() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        '@Service()\n'
        'final class Analytics extends ServiceImpl {}\n';

    // Assert
    await assertInFile(file: 'src/analytics/analytics_service.dart', code: code, at: <String>['Analytics']);
  }

  Future<void> test_contractInAnotherFile() async {
    // Arrange
    write(file: 'src/clock/clock.dart', code: 'abstract interface class Clock {}\n');
    const code =
        '${ServicesRuleTest.import}'
        "import 'clock.dart';\n\n"
        '@Service()\n'
        'final class SystemClock extends ServiceImpl implements Clock {}\n';

    // Assert
    await assertInFile(file: 'src/clock/system_clock.dart', code: code);
  }

  Future<void> test_outsideSrc() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        '@Service()\n'
        'final class Analytics extends ServiceImpl {}\n';

    // Assert
    await assertInFile(file: 'analytics.dart', code: code);
  }

  Future<void> test_notAService() async {
    // Arrange
    const code = 'final class Task {}\n\nabstract interface class Clock {}\n';

    // Assert
    await assertInFile(file: 'src/tasks/task.dart', code: code);
  }

  Future<void> test_fixAddsTheSuffix() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        'abstract interface class Clock {}\n'
        '\n'
        '@Service()\n'
        'final class SystemClock extends ServiceImpl implements Clock {\n'
        '  final List<Clock> others = <Clock>[];\n'
        '}\n';
    final unit = await resolve(file: 'src/clock/clock_service.dart', code: code);

    // Act
    final fixed = await FixRunner(unit).fix(AddServiceSuffix.new);

    // Assert
    expect(fixed, code.replaceAll(' Clock {', ' ClockService {').replaceAll('<Clock>', '<ClockService>'));
  }

  Future<void> test_fixRenamesTheConstructors() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        '@Service()\n'
        'final class Analytics extends ServiceImpl {\n'
        '  const Analytics();\n'
        '\n'
        '  static const Analytics instance = Analytics();\n'
        '}\n';
    final unit = await resolve(file: 'src/analytics/analytics_service.dart', code: code);

    // Act
    final fixed = await FixRunner(unit).fix(AddServiceSuffix.new);

    // Assert
    expect(fixed, code.replaceAll('Analytics', 'AnalyticsService'));
  }

  Future<void> test_fixRunsWithFiberFix() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        '@Service()\n'
        'final class Analytics extends ServiceImpl {}\n';
    final unit = await resolve(file: 'src/analytics/analytics_service.dart', code: code);

    // Act
    final producer = await FixRunner(unit).producerOf(AddServiceSuffix.new);

    // Assert
    expect(producer.canBeAppliedAutomatically, isTrue);
    expect(producer.fixKind, AddServiceSuffix.kind);
    expect(producer.multiFixKind, AddServiceSuffix.kind);
  }

  Future<void> test_serviceWithTwoInterfacesIsLeftToServiceImplContract() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        'abstract interface class FlagService {}\n'
        '\n'
        'abstract interface class Resettable {}\n'
        '\n'
        '@Service()\n'
        'final class FlagServiceImpl extends ServiceImpl implements FlagService, Resettable {}\n';

    // Assert
    await assertInFile(file: 'src/flags/flag_service.dart', code: code);
  }
}
