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

import 'package:fiber_services_lints/src/analysis/services/service_names.dart';
import 'package:fiber_services_lints/src/rules/naming/service_file_name.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceFileNameTest);
  });
}

@reflectiveTest
final class ServiceFileNameTest extends ServicesRuleTest {
  static const String _clock =
      '${ServicesRuleTest.import}'
      'abstract interface class ClockService {}\n'
      '\n'
      '@Service(isInternal: true)\n'
      'final class SystemClockService extends ServiceImpl implements ClockService {}\n';

  @override
  void setUp() {
    rule = ServiceFileName();
    super.setUp();
  }

  Future<void> test_namedAfterTheContract() async {
    // Arrange
    const code = _clock;

    // Assert
    await assertInFile(file: 'src/clock/clock_service.dart', code: code);
  }

  Future<void> test_namedAfterTheImplementation() async {
    // Arrange
    const code = _clock;

    // Assert
    await assertInFile(file: 'src/clock/system_clock_service.dart', code: code, at: <String>['ClockService']);
  }

  Future<void> test_namedWithoutTheSuffix() async {
    // Arrange
    const code = _clock;

    // Assert
    await assertInFile(file: 'src/clock/clock.dart', code: code, at: <String>['ClockService']);
  }

  Future<void> test_serviceReadAsItself() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        '@Service()\n'
        'final class LaunchCounterService extends ServiceImpl {}\n';

    // Assert
    await assertInFile(file: 'src/stats/launch_counter_service.dart', code: code);
  }

  Future<void> test_serviceReadAsItselfInAnotherFile() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        '@Service()\n'
        'final class LaunchCounterService extends ServiceImpl {}\n';

    // Assert
    await assertInFile(file: 'src/stats/counter.dart', code: code, at: <String>['LaunchCounterService']);
  }

  Future<void> test_nameWithoutTheSuffix() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        '@Service()\n'
        'final class Analytics extends ServiceImpl {}\n';

    // Assert
    await assertInFile(file: 'src/analytics/analytics.dart', code: code, at: <String>['Analytics']);
  }

  Future<void> test_twoServicesInOneFile() async {
    // Arrange
    const code =
        '$_clock\n'
        '@Service()\n'
        'final class AnalyticsService extends ServiceImpl {}\n';

    // Assert
    await assertInFile(file: 'src/clock/clock_service.dart', code: code, at: <String>['AnalyticsService']);
  }

  Future<void> test_contractWithoutImplementation() async {
    // Arrange
    const code = 'abstract interface class ClockApi {}\n';

    // Assert
    await assertInFile(file: 'src/clock/native_clock.dart', code: code);
  }

  Future<void> test_modelsAndErrors() async {
    // Arrange
    const code = 'final class Task {}\n\nfinal class TaskTitleEmptyError extends Error {}\n';

    // Assert
    await assertInFile(file: 'src/tasks/task.dart', code: code);
  }

  Future<void> test_outsideSrc() async {
    // Arrange
    const code = _clock;

    // Assert
    await assertInFile(file: 'clock.dart', code: code);
  }

  Future<void> test_generatedFile() async {
    // Arrange
    const code = _clock;

    // Assert
    await assertInFile(file: 'src/clock/clock.g.dart', code: code);
  }

  void test_fileNameOf() {
    // Arrange
    const names = <String>['ClockService', 'LaunchCounterService', 'HTTPClientService', 'Analytics', 'Http2Service'];

    // Act
    final fileNames = <String>[for (final name in names) ServiceNames.fileNameOf(name)];

    // Assert
    expect(fileNames, <String>[
      'clock_service.dart',
      'launch_counter_service.dart',
      'http_client_service.dart',
      'analytics_service.dart',
      'http2_service.dart',
    ]);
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
