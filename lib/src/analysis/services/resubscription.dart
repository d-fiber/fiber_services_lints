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
import 'package:fiber_services_lints/src/analysis/services/service_listen.dart';

/// A subscription nested in the handler of another one, and whether its
/// handler cancels the previous subscription before it subscribes again,
/// with the three statements `service_stream_resubscribe` asks, in order:
///
/// ```dart
/// _networkSub = daemon.network.stream.listen((network) {
///   _userSub?.cancel();
///   _userSub = null;
///   _userSub = sdk.user.listen(showUser);
/// });
/// ```
final class Resubscription {
  /// The nested subscription.
  final ServiceListen listen;

  /// The name of the field it is written to.
  final String field;

  /// The statement that writes it, `_userSub = sdk.user.listen(...)`.
  final Statement? statement;

  /// The statement `_userSub?.cancel();` right above, or null.
  final Statement? cancel;

  /// The statement `_userSub = null;` right above [statement], or null.
  final Statement? reset;

  const Resubscription._({
    required this.listen,
    required this.field,
    required this.statement,
    required this.cancel,
    required this.reset,
  });

  /// The nested subscription [listen] written to a field, or null when it is
  /// not nested or written to no field, which
  /// `service_stream_subscription_field` reports.
  static Resubscription? of(ServiceListen listen) {
    final field = listen.field;
    if (listen.outer == null || field == null) return null;
    final name = field.name ?? '';
    final statement = listen.statement;
    final block = statement?.parent;
    if (statement is! ExpressionStatement || block is! Block) {
      return Resubscription._(listen: listen, field: name, statement: null, cancel: null, reset: null);
    }
    final statements = block.statements;
    final index = statements.indexOf(statement);
    for (var at = index - 1; at > 0; at--) {
      if (isReset(statement: statements[at], field: name) && isCancel(statement: statements[at - 1], field: name)) {
        return Resubscription._(
          listen: listen,
          field: name,
          statement: statement,
          cancel: statements[at - 1],
          reset: statements[at],
        );
      }
    }
    final previous = index > 0 ? statements[index - 1] : null;
    final reset = previous != null && isReset(statement: previous, field: name) ? previous : null;
    final above = reset == null ? previous : (index > 1 ? statements[index - 2] : null);
    final cancel = above != null && isCancel(statement: above, field: name) ? above : null;
    return Resubscription._(listen: listen, field: name, statement: statement, cancel: cancel, reset: reset);
  }

  /// Whether the previous subscription is cancelled, then reset, right
  /// above.
  bool get isComplete => cancel != null && reset != null && statement != null;

  /// Whether [statement] cancels the subscription of [field], `_xSub?.cancel();`.
  static bool isCancel({required Statement statement, required String field}) {
    if (statement is! ExpressionStatement) return false;
    var expression = statement.expression;
    if (expression is AwaitExpression) {
      expression = expression.expression;
    }
    if (expression is! MethodInvocation || expression.methodName.name != 'cancel') return false;
    final target = expression.target;
    return target is SimpleIdentifier && target.name == field;
  }

  /// Whether [statement] resets [field] to null, `_xSub = null;`.
  static bool isReset({required Statement statement, required String field}) {
    if (statement is! ExpressionStatement) return false;
    final expression = statement.expression;
    if (expression is! AssignmentExpression || expression.rightHandSide is! NullLiteral) return false;
    final target = expression.leftHandSide;
    return target is SimpleIdentifier && target.name == field;
  }
}
