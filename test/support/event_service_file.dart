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

import 'services_rule_test_base.dart';

/// A service that sends an event and the code the build writes for it, for
/// the tests of the rules of the events: `PaymentServiceImpl` of
/// `lib/src/payments/payment_service.dart` sends `PaymentSucceeded` through
/// `events.payments.paymentSucceeded`.
abstract final class EventServiceFile {
  /// Where the service that sends the event is written.
  static const String path = 'src/payments/payment_service.dart';

  /// The import of the folders of the events, which the build writes.
  static const String registryImport = "import 'package:test/gen/events/events.g.dart';\n";

  /// The import of the file of the event, for a service that listens to it.
  static const String emitterImport = "import 'package:test/src/payments/payment_service.dart';\n";

  /// The part of the file of the event.
  static const String part = "part '../../gen/events/payments/payment_service.g.dart';\n";

  /// The event.
  static const String event =
      "@Event('payment_succeeded')\n"
      'final class PaymentSucceeded {\n'
      '  final String orderId;\n'
      '\n'
      '  const PaymentSucceeded({required this.orderId});\n'
      '}\n';

  /// Where [listener] is written.
  static const String listenerPath = 'src/orders/order_service.dart';

  /// Writes, in [test], the folders of the events and the part of the file
  /// of the event, as the build does.
  static void writeGenerated(ServicesRuleTest test) => test
    ..write(
      file: 'gen/events/events.g.dart',
      code:
          "import 'package:fiber_services/fiber_services.dart';\n"
          '\n'
          'extension ServicesEventsExtension on EventsWriter {\n'
          '  PaymentsEvents get payments => const PaymentsEvents.internal();\n'
          '}\n'
          '\n'
          'final class PaymentsEvents {\n'
          '  const PaymentsEvents.internal();\n'
          '}\n',
    )
    ..write(
      file: 'gen/events/payments/payment_service.g.dart',
      code:
          "part of '../../../src/payments/payment_service.dart';\n"
          '\n'
          'extension PaymentsPaymentServiceEventsExtension on PaymentsEvents {\n'
          '  EventStream<PaymentSucceeded> get paymentSucceeded =>\n'
          "      const EventStream<PaymentSucceeded>.internal(EventName('payment_succeeded'));\n"
          '}\n'
          '\n'
          'extension on EventStream<PaymentSucceeded> {\n'
          '  void send(PaymentSucceeded event) => sendInternal(event);\n'
          '}\n',
    );

  /// The file of the service that sends the event, with [members] in the
  /// body of `PaymentServiceImpl` and [extension] in the body of its
  /// extension, left out when null, and [contract] as the members of its
  /// contract.
  static String emitter({String members = '', String? extension, String contract = ''}) =>
      '${ServicesRuleTest.import}'
      '$registryImport'
      '\n'
      '$part'
      '\n'
      '$event'
      '\n'
      'abstract interface class PaymentService {\n'
      '$contract'
      '}\n'
      '\n'
      '@Service()\n'
      'final class PaymentServiceImpl extends ServiceImpl implements PaymentService {\n'
      '$members'
      '}\n'
      '${extension == null ? '' : '\nextension on PaymentServiceImpl {\n$extension}\n'}';

  /// The file of a service of `lib/src/orders/` that listens to the event,
  /// with [members] in the body of `OrderServiceImpl` and [extension] in
  /// the body of its extension.
  static String listener({String members = '', String extension = ''}) =>
      '${ServicesRuleTest.import}'
      '$registryImport'
      '$emitterImport'
      '\n'
      'abstract interface class OrderService {}\n'
      '\n'
      '@Service()\n'
      'final class OrderServiceImpl extends ServiceImpl implements OrderService {\n'
      '$members'
      '}\n'
      '\n'
      'extension on OrderServiceImpl {\n'
      '$extension'
      '}\n';
}
