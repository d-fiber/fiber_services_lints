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

import 'package:fiber_services_lints/src/fixes/events/freeze_event.dart';
import 'package:fiber_services_lints/src/rules/events/event_field_type.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(EventFieldTypeTest);
  });
}

@reflectiveTest
final class EventFieldTypeTest extends ServicesRuleTest {
  static const String _file = 'src/payments/payment_service.dart';

  static String _eventOf({required String field, required String constructor}) =>
      '${ServicesRuleTest.import}'
      "@Event('payment_succeeded')\n"
      'final class PaymentSucceeded {\n'
      '  $field\n'
      '\n'
      '  $constructor\n'
      '}\n';

  @override
  void setUp() {
    rule = EventFieldType();
    super.setUp();
  }

  Future<void> test_finalAndConst() async {
    // Arrange
    final code = _eventOf(
      field: 'final List<String> orderIds;',
      constructor: 'const PaymentSucceeded({required this.orderIds});',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_mutableField() async {
    // Arrange
    final code = _eventOf(field: 'String orderId;', constructor: 'PaymentSucceeded({required this.orderId});');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['String ^orderId^;', 'class ^PaymentSucceeded^ {']);
  }

  Future<void> test_noConstConstructor() async {
    // Arrange
    final code = _eventOf(field: 'final String orderId;', constructor: 'PaymentSucceeded({required this.orderId});');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['class ^PaymentSucceeded^ {']);
  }

  Future<void> test_fixMakesTheFieldFinalThenTheConstructorConst() async {
    // Arrange
    final code = _eventOf(field: 'String orderId;', constructor: 'PaymentSucceeded({required this.orderId});');
    final unit = await resolve(file: _file, code: code);

    // Act
    final once = await FixRunner(unit).fix(FreezeEvent.new);
    final twice = await FixRunner(await resolve(file: _file, code: once)).fix(FreezeEvent.new);

    // Assert
    expect(
      twice,
      _eventOf(field: 'final String orderId;', constructor: 'const PaymentSucceeded({required this.orderId});'),
    );
  }
}
