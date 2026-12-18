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

import 'package:fiber_services_lints/src/fixes/lifecycle/fix_timer_field.dart';
import 'package:fiber_services_lints/src/rules/lifecycle/service_timer_field.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceTimerFieldTest);
  });
}

@reflectiveTest
final class ServiceTimerFieldTest extends ServicesRuleTest {
  static const String _file = 'src/session/session_service.dart';

  static String _service({required String field, required String read}) =>
      "import 'dart:async';\n"
      '\n'
      "import 'package:fiber_services/fiber_services.dart';\n"
      '\n'
      'abstract interface class SessionService {\n'
      '  int expiry();\n'
      '}\n'
      '\n'
      '@Service()\n'
      'final class SessionServiceImpl extends ServiceImpl implements SessionService {\n'
      '  @override\n'
      '  int expiry() => $read;\n'
      '\n'
      '$field\n'
      '}\n';

  @override
  void setUp() {
    rule = ServiceTimerField();
    super.setUp();
  }

  Future<void> test_canonicalField() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _service(field: '  Timer? _expiryTimer;', read: '_expiryTimer.hashCode'),
    );
  }

  Future<void> test_lateField() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _service(field: '  late Timer _expiry;', read: '_expiry.hashCode'),
      at: <String>['late Timer ^_expiry^;'],
    );
  }

  Future<void> test_message() async {
    // Arrange
    final unit = await resolve(
      file: _file,
      code: _service(field: '  late Timer _expiry;', read: '_expiry.hashCode'),
    );

    // Act
    final message = unit.diagnostics
        .where((diagnostic) => diagnostic.diagnosticCode == ServiceTimerField.code)
        .single
        .message;

    // Assert
    expect(
      message,
      "'_expiry' is not named '_expiryTimer', '_expiry' is not nullable, '_expiry' is late: a service keeps a timer "
      "in a private, nullable field named '_<what>Timer'.",
    );
  }

  Future<void> test_finalNullableField() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _service(field: '  final Timer? _expiryTimer = null;', read: '_expiryTimer.hashCode'),
      at: <String>['Timer? ^_expiryTimer^ ='],
    );
  }

  Future<void> test_fixRenamesAndMakesItNullable() async {
    // Arrange
    final unit = await resolve(
      file: _file,
      code: _service(field: '  late Timer _expiry;', read: '_expiry.hashCode'),
    );

    // Act
    final fixed = await FixRunner(unit).fix(FixTimerField.new);

    // Assert
    expect(fixed, _service(field: '  Timer? _expiryTimer;', read: '_expiryTimer?.hashCode'));
  }
}
