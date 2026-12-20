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

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:fiber_services_lints/src/analysis/services/job_members.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/stream_listen.dart';

/// An event of a services package: a class annotated with `@Event` of
/// fiber_services, which the service of its file sends and any service
/// listens to, through `events`.
///
/// ```dart
/// @Event('payment_succeeded')
/// final class PaymentSucceeded {
///   final String orderId;
///
///   const PaymentSucceeded({required this.orderId});
/// }
///
/// events.payments.paymentSucceeded.send(PaymentSucceeded(orderId: orderId));
/// events.payments.paymentSucceeded.listen((paymentSucceeded) => _paid.add(paymentSucceeded.orderId));
/// ```
final class EventDeclaration {
  /// The annotation the builder writes an event from.
  static const String event = 'Event';

  /// The class of `events.<folders>.<event>`.
  static const String eventStream = 'EventStream';

  /// The class `ServiceImpl.events` returns.
  static const String eventsWriter = 'EventsWriter';

  /// The getter of `ServiceImpl` and `JobTask` that reaches the events.
  static const String getter = 'events';

  /// The declaration of the event.
  final ClassDeclaration node;

  /// The class of the event.
  final ClassElement element;

  const EventDeclaration._({required this.node, required this.element});

  /// The events declared in [unit], in the order they are written.
  static List<EventDeclaration> inUnit(CompilationUnit unit) => <EventDeclaration>[
    for (final declaration in unit.declarations)
      if (declaration is ClassDeclaration) ?of(declaration),
  ];

  /// The event [node] declares, or null when it is not annotated with
  /// `@Event`.
  static EventDeclaration? of(ClassDeclaration node) {
    final element = node.declaredFragment?.element;
    if (element == null || !node.metadata.any(isEventAnnotation)) return null;
    return EventDeclaration._(node: node, element: element);
  }

  /// Whether [element] is a class annotated with `@Event`.
  static bool isEventElement(Element? element) =>
      element is ClassElement && element.metadata.annotations.any((annotation) => _isEvent(annotation.element));

  /// Whether [annotation] is `@Event` of fiber_services.
  static bool isEventAnnotation(Annotation annotation) => _isEvent(annotation.element);

  /// Whether [type] is `EventStream` of fiber_services.
  static bool isEventStream(DartType? type) =>
      type is InterfaceType && type.element.name == eventStream && ServiceDeclaration.isFromFiberServices(type.element);

  /// Whether [listen], a `listen` on a stream, reads an event: its stream is
  /// `events.<folders>.<event>`, maybe after `where`, `map` and the other
  /// steps of [StreamListen.steps].
  static bool isEventListen(MethodInvocation listen) => isOfEventStream(listen.realTarget);

  /// Whether [expression] is an `EventStream`, or one of the
  /// [StreamListen.steps] of one.
  static bool isOfEventStream(Expression? expression) {
    var current = expression;
    while (current != null) {
      if (isEventStream(current.staticType)) return true;
      if (current is ParenthesizedExpression) {
        current = current.expression;
        continue;
      }
      if (current is MethodInvocation && StreamListen.steps.contains(current.methodName.name)) {
        current = current.realTarget;
        continue;
      }
      return false;
    }
    return false;
  }

  /// Whether [node] reads the `events` getter of `ServiceImpl` or
  /// `JobTask`.
  static bool isEventsGetter(SimpleIdentifier node) {
    final element = node.element;
    return node.name == getter &&
        element is GetterElement &&
        ServiceDeclaration.isFromFiberServices(element) &&
        element.returnType.element?.name == eventsWriter;
  }

  /// The name of the class of the event, where a diagnostic about it goes.
  String get name => node.namePart.typeName.lexeme;

  /// The `@Event` of the class.
  Annotation get annotation => node.metadata.firstWhere(isEventAnnotation);

  /// The name the annotation gives the event, `'payment_succeeded'` of
  /// `@Event('payment_succeeded')`, or null when it is not a plain string.
  SimpleStringLiteral? get nameLiteral {
    final argument = annotation.arguments?.arguments.firstOrNull;
    return argument is SimpleStringLiteral ? argument : null;
  }

  /// The member of the event under the folders of its file in `events`:
  /// the class in lowerCamelCase, `paymentSucceeded` for `PaymentSucceeded`.
  /// The name of `@Event` names the event in the logs only.
  String get member => JobMembers.memberOf(name);

  static bool _isEvent(Element? annotated) {
    final type = annotated is ConstructorElement ? annotated.enclosingElement : annotated;
    return type?.name == event && ServiceDeclaration.isFromFiberServices(type);
  }
}
