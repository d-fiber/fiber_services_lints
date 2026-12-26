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

import 'package:fiber_services_lints/src/rules/events/typed_events_only.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/event_service_file.dart';
import '../../../support/services_rule_test_base.dart';

void main() => defineReflectiveSuite(() => defineReflectiveTests(TypedEventsOnlyTest));

@reflectiveTest
final class TypedEventsOnlyTest extends ServicesRuleTest {
  @override
  void setUp() {
    rule = TypedEventsOnly();
    super.setUp();
    EventServiceFile.writeGenerated(this);
    write(file: EventServiceFile.path, code: EventServiceFile.emitter());
    write(
      file: 'gen/fakes.g.dart',
      code: 'abstract final class FakeEvents {\n  static void send(Object event) {}\n}\n',
    );
  }

  Future<void> test_events() async {
    // Arrange
    final code = EventServiceFile.listener(
      members: '  @override\n  Future<void> initialize() async => listenToPaymentSucceeded();\n',
      extension: '  void listenToPaymentSucceeded() => events.payments.paymentSucceeded.listen(print);\n',
    );

    // Assert
    await assertInFile(file: EventServiceFile.listenerPath, code: code);
  }

  Future<void> test_fakeEventsAndHub() async {
    // Arrange
    final code = EventServiceFile.listener(
      extension:
          "  void pay() => FakeEvents.send(const PaymentSucceeded(orderId: 'o1'));\n"
          '\n'
          '  void reset() => EventHub.reset();\n',
    ).replaceFirst(EventServiceFile.registryImport, "import 'package:test/gen/fakes.g.dart';\n");

    // Assert
    await assertInFile(
      file: EventServiceFile.listenerPath,
      code: code,
      at: <String>['^FakeEvents^.send', '^EventHub^.reset'],
    );
  }
}
