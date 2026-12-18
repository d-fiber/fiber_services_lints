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

import 'package:fiber_services_lints/src/rules/lifecycle/service_start_order.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceStartOrderTest);
  });
}

@reflectiveTest
final class ServiceStartOrderTest extends ServicesRuleTest {
  static const String _file = 'src/session/session_service.dart';

  @override
  void setUp() {
    rule = ServiceStartOrder();
    super.setUp();
  }

  /// A clock of the [annotation], and a session of `order: -1` that needs it.
  void _writeClock(String annotation) => write(
    file: 'src/clock/clock_service.dart',
    code:
        '${ServicesRuleTest.import}abstract interface class ClockService {}\n\n'
        '$annotation\n'
        'final class ClockServiceImpl extends ServiceImpl implements ClockService {\n'
        '  ClockServiceImpl();\n'
        '}\n',
  );

  static String _session({String annotation = '@Service(order: -1)'}) =>
      "${ServicesRuleTest.import}import 'package:test/src/clock/clock_service.dart';\n\n"
      'abstract interface class SessionService {}\n'
      '\n'
      '$annotation\n'
      'final class SessionServiceImpl extends ServiceImpl implements SessionService {\n'
      '  final ClockService _clock;\n'
      '\n'
      '  SessionServiceImpl(this._clock);\n'
      '}\n';

  Future<void> test_dependencyCreatedFirst() async {
    // Arrange
    _writeClock('@Service(order: -2)');

    // Assert
    await assertInFile(file: _file, code: _session());
  }

  Future<void> test_sameOrder() async {
    // Arrange
    _writeClock('@Service()');

    // Assert
    await assertInFile(
      file: _file,
      code: _session(annotation: '@Service()'),
    );
  }

  Future<void> test_dependencyCreatedAfter() async {
    // Arrange
    _writeClock('@Service()');

    // Assert
    await assertInFile(file: _file, code: _session(), at: <String>['^this._clock^']);
  }

  Future<void> test_lazyService() async {
    // Arrange
    _writeClock('@Service(order: 2)');

    // Assert
    await assertInFile(
      file: _file,
      code: _session(annotation: '@Service(isLazy: true)'),
    );
  }

  Future<void> test_lazyDependencyNeedsALaterOne() async {
    // Arrange
    _writeClock('@Service(order: 2)');
    write(
      file: 'src/zone/zone_service.dart',
      code:
          "${ServicesRuleTest.import}import 'package:test/src/clock/clock_service.dart';\n\n"
          'abstract interface class ZoneService {}\n\n'
          '@Service(isLazy: true)\n'
          'final class ZoneServiceImpl extends ServiceImpl implements ZoneService {\n'
          '  final ClockService _clock;\n\n'
          '  ZoneServiceImpl(this._clock);\n'
          '}\n',
    );
    const code =
        "${ServicesRuleTest.import}import 'package:test/src/zone/zone_service.dart';\n\n"
        'abstract interface class SessionService {}\n'
        '\n'
        '@Service()\n'
        'final class SessionServiceImpl extends ServiceImpl implements SessionService {\n'
        '  final ZoneService _zone;\n'
        '\n'
        '  SessionServiceImpl(this._zone);\n'
        '}\n';

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^this._zone^']);
  }
}
