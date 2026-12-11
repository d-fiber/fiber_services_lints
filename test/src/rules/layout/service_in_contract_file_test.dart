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

import 'package:fiber_services_lints/src/rules/layout/service_in_contract_file.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceInContractFileTest);
  });
}

@reflectiveTest
final class ServiceInContractFileTest extends ServicesRuleTest {
  static const String _contract = '''
abstract interface class ClockService {
  DateTime now();
}
''';

  @override
  void setUp() {
    rule = ServiceInContractFile();
    super.setUp();
  }

  Future<void> test_serviceBelowItsContract() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}$_contract\n'
        '@Service(isInternal: true)\n'
        'final class SystemClockService extends ServiceImpl implements ClockService {\n'
        '  @override\n'
        '  DateTime now() => DateTime.now();\n'
        '}\n';

    // Assert
    await assertInFile(file: 'src/clock/clock_service.dart', code: code);
  }

  Future<void> test_serviceInAnotherFile() async {
    // Arrange
    write(file: 'src/clock/clock_service.dart', code: _contract);
    const code =
        '${ServicesRuleTest.import}'
        "import 'clock_service.dart';\n\n"
        '@Service(isInternal: true)\n'
        'final class SystemClockService extends ServiceImpl implements ClockService {\n'
        '  @override\n'
        '  DateTime now() => DateTime.now();\n'
        '}\n';

    // Assert
    await assertInFile(file: 'src/clock/system_clock_service.dart', code: code, at: <String>['SystemClockService']);
  }

  Future<void> test_abstractSuperclassInAnotherFile() async {
    // Arrange
    write(file: 'src/clock/clock_service.dart', code: 'abstract class ClockService {\n  DateTime now();\n}\n');
    const code =
        '${ServicesRuleTest.import}'
        "import 'clock_service.dart';\n\n"
        '@Service()\n'
        'final class SystemClockService extends ClockService implements ServiceImpl {\n'
        '  @override\n'
        '  DateTime now() => DateTime.now();\n'
        '\n'
        '  @override\n'
        '  Future<void> init() async {}\n'
        '\n'
        '  @override\n'
        '  void dispose() {}\n'
        '}\n';

    // Assert
    await assertInFile(file: 'src/clock/system_clock_service.dart', code: code, at: <String>['SystemClockService']);
  }

  Future<void> test_everyImplementationInAnotherFile() async {
    // Arrange
    write(file: 'src/clock/clock_service.dart', code: _contract);
    const code =
        '${ServicesRuleTest.import}'
        "import 'clock_service.dart';\n\n"
        '@Service()\n'
        'final class UtcClockService extends ServiceImpl implements ClockService {\n'
        '  @override\n'
        '  DateTime now() => DateTime.now();\n'
        '}\n'
        '\n'
        '@Service()\n'
        'final class LocalClockService extends ServiceImpl implements ClockService {\n'
        '  @override\n'
        '  DateTime now() => DateTime.now();\n'
        '}\n';

    // Assert
    await assertInFile(file: 'src/clock/clocks.dart', code: code, at: <String>['UtcClockService', 'LocalClockService']);
  }

  Future<void> test_serviceReadAsItself() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        '@Service()\n'
        'final class AnalyticsService extends ServiceImpl {\n'
        '  const AnalyticsService();\n'
        '}\n';

    // Assert
    await assertInFile(file: 'src/analytics/analytics_service.dart', code: code);
  }

  Future<void> test_twoInterfaces() async {
    // Arrange
    write(file: 'src/clock/clock_service.dart', code: '$_contract\nabstract interface class Ticker {}\n');
    const code =
        '${ServicesRuleTest.import}'
        "import 'clock_service.dart';\n\n"
        '@Service()\n'
        'final class SystemClockService extends ServiceImpl implements ClockService, Ticker {\n'
        '  @override\n'
        '  DateTime now() => DateTime.now();\n'
        '}\n';

    // Assert
    await assertInFile(file: 'src/clock/system_clock_service.dart', code: code);
  }

  Future<void> test_contractOfAnotherPackage() async {
    // Arrange
    const code =
        '${ServicesRuleTest.import}'
        "import 'package:clock/clock.dart';\n\n"
        '@Service()\n'
        'final class SystemClockService extends ServiceImpl implements ClockService {\n'
        '  @override\n'
        '  DateTime now() => DateTime.now();\n'
        '}\n';

    // Assert
    await assertInFile(file: 'src/clock/clock_service.dart', code: code);
  }

  Future<void> test_generatedContract() async {
    // Arrange
    write(file: 'gen/pigeon/clock_api.g.dart', code: _contract);
    const code =
        '${ServicesRuleTest.import}'
        "import '../../gen/pigeon/clock_api.g.dart';\n\n"
        '@Service()\n'
        'final class SystemClockService extends ServiceImpl implements ClockService {\n'
        '  @override\n'
        '  DateTime now() => DateTime.now();\n'
        '}\n';

    // Assert
    await assertInFile(file: 'src/clock/clock_service.dart', code: code);
  }

  Future<void> test_contractWithoutImplementation() async {
    // Arrange
    const code = _contract;

    // Assert
    await assertInFile(file: 'src/clock/clock_service.dart', code: code);
  }

  Future<void> test_notAService() async {
    // Arrange
    write(file: 'src/clock/clock_service.dart', code: _contract);
    const code =
        "import 'clock_service.dart';\n\n"
        'final class FakeClockService implements ClockService {\n'
        '  @override\n'
        '  DateTime now() => DateTime.now();\n'
        '}\n';

    // Assert
    await assertInFile(file: 'src/clock/fake_clock.dart', code: code);
  }

  Future<void> test_generatedService() async {
    // Arrange
    write(file: 'src/clock/clock_service.dart', code: _contract);
    const code =
        '${ServicesRuleTest.import}'
        "import '../src/clock/clock_service.dart';\n\n"
        '@Service()\n'
        'final class SystemClockService extends ServiceImpl implements ClockService {\n'
        '  @override\n'
        '  DateTime now() => DateTime.now();\n'
        '}\n';

    // Assert
    await assertInFile(file: 'gen/clock.g.dart', code: code);
  }

  Future<void> test_test() async {
    // Arrange
    write(file: 'src/clock/clock_service.dart', code: _contract);
    const code =
        '${ServicesRuleTest.import}'
        "import 'package:test/src/clock/clock_service.dart';\n\n"
        '@Service()\n'
        'final class TestClockService extends ServiceImpl implements ClockService {\n'
        '  @override\n'
        '  DateTime now() => DateTime.now();\n'
        '}\n';

    // Assert
    await assertDiagnosticsInFile(newFile('$testPackageRootPath/test/clock_test.dart', code).path, []);
  }
}
