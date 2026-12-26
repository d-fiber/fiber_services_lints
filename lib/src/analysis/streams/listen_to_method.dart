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
import 'package:analyzer/source/source_range.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_extension.dart';
import 'package:fiber_services_lints/src/analysis/streams/listener_method.dart';
import 'package:fiber_services_lints/src/analysis/streams/resubscription.dart';
import 'package:fiber_services_lints/src/analysis/streams/service_listen.dart';

/// A `listenTo` method of a service that keeps its subscription in a
/// field, with where it is called and whether it can run again while the
/// field is still subscribed.
///
/// A `listenTo` called once, from `initialize()`, subscribes once, and stays an
/// arrow. One called from a handler or from any other method can run again,
/// so it cancels the previous subscription first, itself:
///
/// ```dart
/// void listenToMessages() {
///   _pendingSub?.cancel();
///   _pendingSub = null;
///
///   _pendingSub = _messages.stream.listen(onMessages);
/// }
/// ```
final class ListenToMethod {
  /// The names of the methods that start a service, which run once.
  static const List<String> startMethods = <String>['initialize', 'start'];

  /// The method and its subscription.
  final ListenerMethod listener;

  /// The name of the field the subscription is kept in, such as
  /// `_pendingSub`.
  final String field;

  /// The calls of the method in the service and its extension.
  final List<MethodInvocation> calls;

  /// Whether the method runs at most once, from the start of the service.
  final bool isStartOnly;

  const ListenToMethod._({required this.listener, required this.field, required this.calls, required this.isStartOnly});

  /// The `listenTo` methods of [service] that keep their subscription in a
  /// field, written as one `listen`.
  static List<ListenToMethod> of({required ServiceDeclaration service, required CompilationUnit unit}) {
    final extension = ServiceExtension(service: service, unit: unit, content: '');
    final body = service.node.body;
    final methods = <MethodDeclaration>[
      if (body is BlockClassBody) ...body.members.whereType<MethodDeclaration>(),
      ...extension.methods,
    ];
    final calls = <Element, List<MethodInvocation>>{};
    final tornOff = <Element>{};
    final finder = _CallFinder(calls: calls, tornOff: tornOff);
    for (final method in methods) {
      method.body.accept(finder);
    }
    final extensionMethods = extension.methods;
    final result = <ListenToMethod>[];
    for (final listener in ListenerMethod.of(service: service, unit: unit)) {
      final field = listener.listen.field?.name;
      final element = listener.method.declaredFragment?.element;
      if (field == null || element == null || !listener.isPlainSubscription || listener.extra.isNotEmpty) continue;
      result.add(
        ListenToMethod._(
          listener: listener,
          field: field,
          calls: calls[element] ?? const <MethodInvocation>[],
          isStartOnly: _isStartOnly(
            method: listener.method,
            calls: calls,
            tornOff: tornOff,
            extensionMethods: extensionMethods,
            visited: <MethodDeclaration>{},
          ),
        ),
      );
    }
    return result;
  }

  /// Whether [listen], a subscription of [service] declared in [unit],
  /// runs at most once: it is written in no handler and no other function,
  /// and its method runs at most once, from the start of the service. Such
  /// a subscription is kept in no field, since nothing cancels it; one that
  /// can run again is kept in `_<what>Sub`, so that it cancels the previous
  /// one first.
  ///
  /// A member of the class other than `initialize()` and `start()` runs each time
  /// the app calls it, and a method of the extension called nowhere is
  /// taken to run once.
  static bool runsOnce({
    required ServiceListen listen,
    required ServiceDeclaration service,
    required CompilationUnit unit,
  }) {
    final method = listen.method;
    final closure = listen.node.thisOrAncestorOfType<FunctionExpression>();
    if (listen.outer != null || (closure != null && closure.offset > method.offset)) return false;
    final extension = ServiceExtension(service: service, unit: unit, content: '');
    final extensionMethods = extension.methods;
    final isInClass = !extensionMethods.contains(method);
    if (isInClass) return startMethods.contains(method.name.lexeme);
    final body = service.node.body;
    final calls = <Element, List<MethodInvocation>>{};
    final tornOff = <Element>{};
    final finder = _CallFinder(calls: calls, tornOff: tornOff);
    for (final declared in <MethodDeclaration>[
      if (body is BlockClassBody) ...body.members.whereType<MethodDeclaration>(),
      ...extensionMethods,
    ]) {
      declared.body.accept(finder);
    }
    return _isStartOnly(
      method: method,
      calls: calls,
      tornOff: tornOff,
      extensionMethods: extensionMethods,
      visited: <MethodDeclaration>{},
    );
  }

  /// The method.
  MethodDeclaration get method => listener.method;

  /// The statement `_xSub?.cancel();` of the method, or null.
  Statement? get cancel => _statements.where((statement) => isCancel(statement)).firstOrNull;

  /// The statement `_xSub = null;` of the method, or null.
  Statement? get reset => _statements.where((statement) => isReset(statement)).firstOrNull;

  /// Whether the method cancels and resets its field before it subscribes.
  bool get isCancelling => cancel != null && reset != null;

  /// Whether [statement] cancels the field, `_xSub?.cancel();`.
  bool isCancel(Statement statement) => Resubscription.isCancel(statement: statement, field: field);

  /// Whether [statement] resets the field, `_xSub = null;`.
  bool isReset(Statement statement) => Resubscription.isReset(statement: statement, field: field);

  /// The statements that cancel and reset the field in the function that
  /// holds [call], when that function also calls the method: the caller
  /// cancels what the method should.
  List<Statement> cancelsAround(MethodInvocation call) {
    final body = call.thisOrAncestorOfType<FunctionBody>();
    if (body is! BlockFunctionBody) return const <Statement>[];
    final statements = body.block.statements;
    final cancel = statements.where(isCancel).firstOrNull;
    final reset = statements.where(isReset).firstOrNull;
    return cancel == null || reset == null ? const <Statement>[] : <Statement>[cancel, reset];
  }

  /// The text of the subscription, `_xSub = stream.listen(handler)`.
  Expression get subscription {
    final body = method.body;
    if (body is ExpressionFunctionBody) return body.expression;
    return (listener.subscription! as ExpressionStatement).expression;
  }

  /// The body of the method written again with the cancel, the reset, a
  /// blank line and the subscription, indented under [indent], the
  /// indentation of the method.
  String bodyWithCancel({required String content, required String indent}) {
    final inner = '$indent  ';
    final text = content.substring(subscription.offset, subscription.end);
    return '{\n$inner$field?.cancel();\n$inner$field = null;\n\n$inner$text;\n$indent}';
  }

  /// The body of the method written again as an arrow, without the cancel.
  String arrowBody(String content) => '=> ${content.substring(subscription.offset, subscription.end)};';

  /// The range of the body of the method.
  SourceRange get bodyRange => SourceRange(method.body.offset, method.body.length);

  List<Statement> get _statements {
    final body = method.body;
    return body is BlockFunctionBody ? body.block.statements : const <Statement>[];
  }

  /// Whether [method] runs at most once, from the start of the service: it
  /// is `initialize()` or `start()`, or it is called once, outside any function
  /// written in another one, by a method that runs at most once. A method
  /// given as a handler runs for each value, and a `listenTo` called
  /// nowhere is left alone.
  static bool _isStartOnly({
    required MethodDeclaration method,
    required Map<Element, List<MethodInvocation>> calls,
    required Set<Element> tornOff,
    required List<MethodDeclaration> extensionMethods,
    required Set<MethodDeclaration> visited,
  }) {
    if (startMethods.contains(method.name.lexeme) && !extensionMethods.contains(method)) return true;
    final element = method.declaredFragment?.element;
    if (element == null || tornOff.contains(element) || !visited.add(method)) return false;
    final found = calls[element] ?? const <MethodInvocation>[];
    if (found.length != 1) return found.isEmpty && visited.length == 1;
    final call = found.single;
    final caller = call.thisOrAncestorOfType<MethodDeclaration>();
    final closure = call.thisOrAncestorOfType<FunctionExpression>();
    if (caller == null || (closure != null && closure.offset > caller.offset)) return false;
    return _isStartOnly(
      method: caller,
      calls: calls,
      tornOff: tornOff,
      extensionMethods: extensionMethods,
      visited: visited,
    );
  }
}

/// Finds the calls of the methods of a service, by the element called,
/// and the methods given as a value, such as a handler.
final class _CallFinder extends RecursiveAstVisitor<void> {
  final Map<Element, List<MethodInvocation>> calls;
  final Set<Element> tornOff;

  _CallFinder({required this.calls, required this.tornOff});

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final element = node.element;
    final parent = node.parent;
    final isCalled = parent is MethodInvocation && parent.methodName == node;
    if (element is MethodElement && !isCalled) tornOff.add(element.baseElement);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final element = node.methodName.element;
    if (element != null) calls.putIfAbsent(element.baseElement, () => <MethodInvocation>[]).add(node);
    super.visitMethodInvocation(node);
  }
}
