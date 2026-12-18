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
import 'package:fiber_services_lints/src/analysis/services/resubscription.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_listen.dart';
import 'package:fiber_services_lints/src/analysis/services/stream_listen.dart';

/// A method of the extension of a service that subscribes to a stream, and
/// the statements it holds besides that subscription, which
/// `service_stream_listener_alone` reports: a `listenTo` method is the
/// subscription alone, `_networkSub = daemon.network.stream.listen(...)`.
final class ListenerMethod {
  /// The method.
  final MethodDeclaration method;

  /// Its first subscription.
  final ServiceListen listen;

  /// The statement of the block that holds [listen], or null in an arrow
  /// body.
  final Statement? subscription;

  /// The statements besides [subscription], in order.
  final List<Statement> extra;

  /// Whether the subscription is written as one `listen`, kept in a field or
  /// not, and nothing else.
  final bool isPlainSubscription;

  const ListenerMethod._({
    required this.method,
    required this.listen,
    required this.subscription,
    required this.extra,
    required this.isPlainSubscription,
  });

  /// The methods of the extension of [service], declared in [unit], that
  /// subscribe to a stream.
  static List<ListenerMethod> of({required ServiceDeclaration service, required CompilationUnit unit}) {
    final methods = <ListenerMethod>[];
    final first = ServiceListen.firstByExtensionMethod(service: service, unit: unit);
    for (final MapEntry(key: method, value: listen) in first.entries) {
      final body = method.body;
      if (body is ExpressionFunctionBody) {
        methods.add(
          ListenerMethod._(
            method: method,
            listen: listen,
            subscription: null,
            extra: const <Statement>[],
            isPlainSubscription: _isPlain(expression: body.expression, listen: listen.node),
          ),
        );
        continue;
      }
      if (body is! BlockFunctionBody) continue;
      final statements = body.block.statements;
      final subscription = statements.where((statement) => _holds(statement: statement, node: listen.node)).first;
      methods.add(
        ListenerMethod._(
          method: method,
          listen: listen,
          subscription: subscription,
          extra: <Statement>[
            for (final statement in statements)
              if (statement != subscription && !_isReset(statement: statement, field: listen.field?.name)) statement,
          ],
          isPlainSubscription:
              subscription is ExpressionStatement && _isPlain(expression: subscription.expression, listen: listen.node),
        ),
      );
    }
    return methods;
  }

  /// Whether [statement] subscribes to a stream outside any handler.
  static bool holdsListen(Statement statement) {
    final finder = _ListenFinder();
    statement.accept(finder);
    return finder.isFound;
  }

  /// Whether [statement] cancels or resets [field], as a subscription that
  /// replaces the one of the field does first.
  static bool _isReset({required Statement statement, required String? field}) =>
      field != null &&
      (Resubscription.isCancel(statement: statement, field: field) ||
          Resubscription.isReset(statement: statement, field: field));

  static bool _holds({required Statement statement, required AstNode node}) =>
      node.offset >= statement.offset && node.end <= statement.end;

  static bool _isPlain({required Expression expression, required MethodInvocation listen}) {
    if (expression == listen) return true;
    return expression is AssignmentExpression && expression.rightHandSide == listen;
  }
}

/// Finds a `listen` written outside the functions of a statement.
final class _ListenFinder extends RecursiveAstVisitor<void> {
  bool isFound = false;

  @override
  void visitFunctionExpression(FunctionExpression node) {}

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (StreamListen.isListen(node)) {
      isFound = true;
      return;
    }
    super.visitMethodInvocation(node);
  }
}
