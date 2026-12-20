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

import 'package:fiber_services_lints/src/fixes/events/add_event_annotation.dart';
import 'package:fiber_services_lints/src/rules/events/event_annotation.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(EventAnnotationTest);
  });
}

@reflectiveTest
final class EventAnnotationTest extends ServicesRuleTest {
  static const String _file = 'src/payments/payment_service.dart';

  static String _fileOf({String annotation = '', String sent = 'PaymentSucceeded'}) =>
      "import 'dart:async';\n"
      '\n'
      '${ServicesRuleTest.import}'
      "${sent == 'Payment' ? "import 'package:test/models/payments/payment.dart';\n" : ''}"
      '\n'
      '${annotation}final class PaymentSucceeded {\n'
      '  const PaymentSucceeded();\n'
      '}\n'
      '\n'
      'abstract interface class PaymentService {}\n'
      '\n'
      '@Service()\n'
      'final class PaymentServiceImpl extends ServiceImpl implements PaymentService {\n'
      '  late final StreamSink<$sent> _sent;\n'
      '}\n';

  @override
  void setUp() {
    rule = EventAnnotation();
    super.setUp();
    write(file: 'models/payments/payment.dart', code: 'final class Payment {\n  const Payment();\n}\n');
  }

  Future<void> test_sentThroughAController() async {
    // Assert
    await assertInFile(file: _file, code: _fileOf(), at: <String>['class ^PaymentSucceeded^ {']);
  }

  Future<void> test_annotated() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _fileOf(annotation: "@Event('payment_succeeded')\n"),
    );
  }

  Future<void> test_modelAndDartTypesAreLeftAlone() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _fileOf(sent: 'Payment'),
    );
    await assertInFile(
      file: _file,
      code: _fileOf(sent: 'int'),
    );
  }

  Future<void> test_fixAddsTheAnnotation() async {
    // Arrange
    final unit = await resolve(file: _file, code: _fileOf());

    // Act
    final fixed = await FixRunner(unit).fix(AddEventAnnotation.new);

    // Assert
    expect(fixed, _fileOf(annotation: "@Event('payment_succeeded')\n"));
  }
}
