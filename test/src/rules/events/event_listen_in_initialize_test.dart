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

import 'package:fiber_services_lints/src/rules/events/event_listen_in_initialize.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/event_service_file.dart';
import '../../../support/services_rule_test_base.dart';

void main() => defineReflectiveSuite(() => defineReflectiveTests(EventListenInInitializeTest));

@reflectiveTest
final class EventListenInInitializeTest extends ServicesRuleTest {
  static const String _listenTo =
      '  void listenToPaymentSucceeded() => events.payments.paymentSucceeded.listen(print);\n';

  @override
  void setUp() {
    rule = EventListenInInitialize();
    super.setUp();
    EventServiceFile.writeGenerated(this);
    write(file: EventServiceFile.path, code: EventServiceFile.emitter());
  }

  Future<void> test_onceFromInitialize() async {
    // Arrange
    final code = EventServiceFile.listener(
      members: '  @override\n  Future<void> initialize() async => listenToPaymentSucceeded();\n',
      extension: _listenTo,
    );

    // Assert
    await assertInFile(file: EventServiceFile.listenerPath, code: code);
  }

  Future<void> test_fromAHandler() async {
    // Arrange
    final code = EventServiceFile.listener(
      members:
          '  final ObservableBoolean _network = ObservableBoolean();\n'
          '\n'
          '  @override\n'
          '  Future<void> initialize() async => _network.stream.listen(onNetwork);\n',
      extension: '  void onNetwork(bool isOnline) => listenToPaymentSucceeded();\n\n$_listenTo',
    );

    // Assert
    await assertInFile(file: EventServiceFile.listenerPath, code: code, at: <String>['paymentSucceeded.^listen^']);
  }

  Future<void> test_inALazyService() async {
    // Arrange
    final code = EventServiceFile.listener(
      members: '  void follow() => listenToPaymentSucceeded();\n',
      extension: _listenTo,
    ).replaceFirst('@Service()', '@Service(isLazy: true)');

    // Assert
    await assertInFile(file: EventServiceFile.listenerPath, code: code, at: <String>['paymentSucceeded.^listen^']);
  }

  Future<void> test_outsideAService() async {
    // Arrange
    final code =
        '${ServicesRuleTest.import}'
        '${EventServiceFile.registryImport}'
        '${EventServiceFile.emitterImport}'
        '\n'
        'void follow(EventsWriter events) => events.payments.paymentSucceeded.listen(print);\n';

    // Assert
    await assertInFile(file: 'src/orders/order_events.dart', code: code, at: <String>['paymentSucceeded.^listen^']);
  }
}
