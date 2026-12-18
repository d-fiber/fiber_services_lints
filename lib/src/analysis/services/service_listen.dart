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
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_extension.dart';
import 'package:fiber_services_lints/src/analysis/services/stream_listen.dart';

/// A subscription to a stream written in a service, in its class or in its
/// extension, with where it is and where it is kept.
///
/// ```dart
/// extension on SyncServiceImpl {
///   void listenToNetwork() => _networkSub = daemon.network.stream.listen((network) {
///     _userSub?.cancel();
///     _userSub = null;
///     _userSub = sdk.user.listen(showUser); // nested in the handler of _networkSub
///   });
/// }
/// ```
final class ServiceListen {
  /// The `listen` call.
  final MethodInvocation node;

  /// The method of the class or of its extension that writes it.
  final MethodDeclaration method;

  /// The `listen` whose handler holds this one, or null when it is not
  /// nested.
  final MethodInvocation? outer;

  const ServiceListen._({required this.node, required this.method, required this.outer});

  /// The subscriptions of [service], declared in [unit], in the order of the
  /// file.
  static List<ServiceListen> of({required ServiceDeclaration service, required CompilationUnit unit}) {
    final extension = ServiceExtension(service: service, unit: unit, content: '');
    final body = service.node.body;
    final methods = <MethodDeclaration>[
      if (body is BlockClassBody) ...body.members.whereType<MethodDeclaration>(),
      ...extension.methods,
    ];
    final listens = <ServiceListen>[];
    for (final method in methods) {
      method.body.accept(_Finder(method: method, listens: listens));
    }
    return listens;
  }

  /// The extension methods of [service] that subscribe to a stream outside
  /// any handler, each with its first subscription.
  static Map<MethodDeclaration, ServiceListen> firstByExtensionMethod({
    required ServiceDeclaration service,
    required CompilationUnit unit,
  }) {
    final extension = ServiceExtension(service: service, unit: unit, content: '');
    final methods = extension.methods;
    final first = <MethodDeclaration, ServiceListen>{};
    for (final listen in of(service: service, unit: unit)) {
      if (listen.outer == null && methods.contains(listen.method)) {
        first.putIfAbsent(listen.method, () => listen);
      }
    }
    return first;
  }

  /// The handler given to the `listen`, its first argument, or null.
  Expression? get handler {
    final arguments = node.argumentList.arguments;
    final first = arguments.firstOrNull;
    return first is Expression ? first : null;
  }

  /// The field the subscription is written to, `_networkSub = ...listen(...)`,
  /// or null when it is kept nowhere or in something else.
  FieldElement? get field {
    final parent = _parentOf(node);
    if (parent is! AssignmentExpression || _unparenthesized(parent.rightHandSide) != node) return null;
    final element = parent.writeElement;
    final variable = element is PropertyAccessorElement ? element.variable : element;
    return variable is FieldElement && !variable.isStatic ? variable : null;
  }

  /// The statement that holds the `listen`, or null when it is the
  /// expression of an arrow body.
  Statement? get statement => node.thisOrAncestorOfType<Statement>();

  static AstNode? _parentOf(AstNode node) {
    var parent = node.parent;
    while (parent is ParenthesizedExpression) {
      parent = parent.parent;
    }
    return parent;
  }

  static Expression _unparenthesized(Expression expression) {
    var current = expression;
    while (current is ParenthesizedExpression) {
      current = current.expression;
    }
    return current;
  }
}

/// Finds the subscriptions of one method, with the one each is nested in.
final class _Finder extends RecursiveAstVisitor<void> {
  final MethodDeclaration method;
  final List<ServiceListen> listens;
  final List<MethodInvocation> _outer = <MethodInvocation>[];

  _Finder({required this.method, required this.listens});

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (!StreamListen.isListen(node)) {
      super.visitMethodInvocation(node);
      return;
    }
    listens.add(ServiceListen._(node: node, method: method, outer: _outer.lastOrNull));
    node.target?.accept(this);
    _outer.add(node);
    node.argumentList.accept(this);
    _outer.removeLast();
  }
}
