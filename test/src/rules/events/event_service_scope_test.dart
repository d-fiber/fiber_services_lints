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

import 'package:fiber_services_lints/src/rules/events/event_service_scope.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/event_service_file.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(EventServiceScopeTest);
  });
}

@reflectiveTest
final class EventServiceScopeTest extends ServicesRuleTest {
  @override
  void setUp() {
    rule = EventServiceScope();
    super.setUp();
    EventServiceFile.writeGenerated(this);
  }

  Future<void> test_sentByTheServiceOfItsFile() async {
    // Arrange
    final code = EventServiceFile.emitter(
      contract: '  void pay(String orderId);\n',
      members: '  @override\n  void pay(String orderId) => sendPaymentSucceeded(orderId);\n',
      extension:
          '  void sendPaymentSucceeded(String orderId) =>\n'
          '      events.payments.paymentSucceeded.send(PaymentSucceeded(orderId: orderId));\n',
    );

    // Assert
    await assertInFile(file: EventServiceFile.path, code: code);
  }

  Future<void> test_sentFromAnotherFile() async {
    // Arrange
    write(file: EventServiceFile.path, code: EventServiceFile.emitter());
    final code =
        '${EventServiceFile.listener(extension: '  void pay() => events.payments.paymentSucceeded.send(const PaymentSucceeded(orderId: \'o1\'));\n')}'
        '\n'
        'extension on EventStream<PaymentSucceeded> {\n'
        '  void send(PaymentSucceeded event) {}\n'
        '}\n';

    // Assert
    await assertInFile(
      file: EventServiceFile.listenerPath,
      code: code,
      at: <String>["events.payments.paymentSucceeded.send(const PaymentSucceeded(orderId: 'o1'))"],
    );
  }

  Future<void> test_sendInternal() async {
    // Arrange
    final code = EventServiceFile.emitter(
      contract: '  void pay(String orderId);\n',
      members: '  @override\n  void pay(String orderId) => sendPaymentSucceeded(orderId);\n',
      extension:
          '  void sendPaymentSucceeded(String orderId) =>\n'
          '      events.payments.paymentSucceeded.sendInternal(PaymentSucceeded(orderId: orderId));\n',
    );

    // Assert
    await assertInFile(
      file: EventServiceFile.path,
      code: code,
      at: <String>['events.payments.paymentSucceeded.sendInternal(PaymentSucceeded(orderId: orderId))'],
    );
  }
}
