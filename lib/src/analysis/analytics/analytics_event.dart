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
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:fiber_services_lints/src/analysis/naming/snake_case.dart';

/// The names an analytics event is sent with, written in a class that
/// extends `AnalytikaEvent`, and the name it takes from its class.
///
/// An event is sent with the name of its class in snake case, so a
/// dashboard reads the same name as the code:
///
/// ```dart
/// final class TaskAdded extends AnalytikaEvent {
///   static const AnalytikaEventName eventName = AnalytikaEventName('task_added');
///
///   @override
///   AnalytikaEventName get name => eventName;
/// }
/// ```
///
/// Each `AnalytikaEventName('...')` of the class given a plain string is
/// read, wherever it is written: a static constant or the `name` getter.
final class AnalyticsEvent {
  /// The name of the class every event extends.
  static const String event = 'AnalytikaEvent';

  /// The name of the type of the name of an event.
  static const String eventName = 'AnalytikaEventName';

  /// The class of the event.
  final ClassDeclaration node;

  /// The name the event takes, such as `task_added`.
  final String name;

  /// The names written in the class.
  final List<SimpleStringLiteral> literals;

  const AnalyticsEvent._({required this.node, required this.name, required this.literals});

  /// The events declared in [unit], in the order of the file. An abstract
  /// class is a family of events, sent by its subclasses, and is left out.
  static List<AnalyticsEvent> inUnit(CompilationUnit unit) => <AnalyticsEvent>[
    for (final declaration in unit.declarations)
      if (declaration is ClassDeclaration) ?of(declaration),
  ];

  /// The event [node] declares, or null when it declares none.
  static AnalyticsEvent? of(ClassDeclaration node) {
    final element = node.declaredFragment?.element;
    if (element == null || element.isAbstract || !element.allSupertypes.any((type) => _isEvent(type.element))) {
      return null;
    }
    final literals = _Literals();
    node.body.accept(literals);
    return AnalyticsEvent._(node: node, name: SnakeCase.of(node.namePart.typeName.lexeme), literals: literals.found);
  }

  /// The names written in the class that are not [name].
  List<SimpleStringLiteral> get wrong => <SimpleStringLiteral>[
    for (final literal in literals)
      if (literal.value != name) literal,
  ];

  static bool _isEvent(InterfaceElement element) => element.name == event;
}

/// The plain strings given to `AnalytikaEventName(...)`.
final class _Literals extends RecursiveAstVisitor<void> {
  final List<SimpleStringLiteral> found = <SimpleStringLiteral>[];

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (node.constructorName.type.name.lexeme == AnalyticsEvent.eventName) {
      _add(node.argumentList);
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.target == null && node.methodName.name == AnalyticsEvent.eventName) {
      _add(node.argumentList);
    }
    super.visitMethodInvocation(node);
  }

  void _add(ArgumentList list) {
    final arguments = list.arguments;
    final first = arguments.firstOrNull;
    if (arguments.length == 1 && first is SimpleStringLiteral) {
      found.add(first);
    }
  }
}
