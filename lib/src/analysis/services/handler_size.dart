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
import 'package:fiber_services_lints/src/analysis/services/stream_listen.dart';

/// How much a handler of a subscription does: a simple one is written in
/// the `listen` as a function, a complex one is a method of the extension
/// given by name.
///
/// ```dart
/// // simple: in place
/// _userSub = sdk.user.listen((user) => _user.value = user);
///
/// // complex: a method of the extension
/// _networkSub = daemon.network.stream.listen(syncWhenOnline);
/// ```
///
/// A handler is simple when it holds at most [maxSimpleStatements]
/// statements, and no loop, `try`, `switch` nor function of its own. A
/// subscription nested in it counts as one statement, with the two that
/// cancel the previous one anywhere above it in the same block, and its own
/// handler is judged apart.
final class HandlerSize {
  /// The most statements a simple handler holds. Above it, or with a loop,
  /// a `try`, a `switch` or a function of its own, a handler is complex.
  static const int maxSimpleStatements = 3;

  /// The statements counted.
  final int statements;

  /// Why the handler is complex whatever its length, such as `a loop`, or
  /// null.
  final String? structure;

  const HandlerSize._({required this.statements, required this.structure});

  /// The size of [body], the body of a handler.
  static HandlerSize of(FunctionBody body) {
    final counter = _Counter();
    if (body is ExpressionFunctionBody) {
      counter.statements = 1;
      body.expression.accept(counter);
    } else {
      body.accept(counter);
    }
    return HandlerSize._(statements: counter.statements, structure: counter.structure);
  }

  /// Whether the handler is simple.
  bool get isSimple => structure == null && statements <= maxSimpleStatements;

  /// Why it is complex, as a diagnostic says it.
  String get reason => structure ?? '$statements statements, more than $maxSimpleStatements';
}

/// Counts the statements of a handler and finds what makes it complex.
final class _Counter extends RecursiveAstVisitor<void> {
  int statements = 0;
  String? structure;

  @override
  void visitBlock(Block node) {
    final skipped = _resetsOf(node);
    for (final statement in node.statements) {
      if (skipped.contains(statement)) continue;
      statement.accept(this);
    }
  }

  @override
  void visitExpressionStatement(ExpressionStatement node) {
    statements++;
    super.visitExpressionStatement(node);
  }

  @override
  void visitVariableDeclarationStatement(VariableDeclarationStatement node) {
    statements++;
    super.visitVariableDeclarationStatement(node);
  }

  /// A `return` without a value only ends the handler, as in
  /// `if (!isOnline) return;`, and does not count.
  @override
  void visitReturnStatement(ReturnStatement node) {
    if (node.expression != null) statements++;
    super.visitReturnStatement(node);
  }

  @override
  void visitIfStatement(IfStatement node) {
    statements++;
    super.visitIfStatement(node);
  }

  @override
  void visitForStatement(ForStatement node) => structure ??= 'a loop';

  @override
  void visitForElement(ForElement node) => structure ??= 'a loop';

  @override
  void visitWhileStatement(WhileStatement node) => structure ??= 'a loop';

  @override
  void visitDoStatement(DoStatement node) => structure ??= 'a loop';

  @override
  void visitTryStatement(TryStatement node) => structure ??= "a 'try'";

  @override
  void visitSwitchStatement(SwitchStatement node) => structure ??= "a 'switch'";

  @override
  void visitSwitchExpression(SwitchExpression node) => structure ??= "a 'switch'";

  @override
  void visitFunctionExpression(FunctionExpression node) => structure ??= 'a function of its own';

  @override
  void visitFunctionDeclarationStatement(FunctionDeclarationStatement node) => structure ??= 'a function of its own';

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (!StreamListen.isListen(node)) {
      super.visitMethodInvocation(node);
      return;
    }
    node.target?.accept(this);
    for (final argument in node.argumentList.arguments) {
      if (argument is! FunctionExpression) {
        argument.accept(this);
      }
    }
  }

  /// The statements that cancel and reset a field above a subscription
  /// written to it in the same block, which count with it, as one.
  static Set<Statement> _resetsOf(Block block) {
    final skipped = <Statement>{};
    final statements = block.statements;
    for (var index = 0; index < statements.length; index++) {
      final name = _subscribedField(statements[index]);
      if (name == null) continue;
      final earlier = statements.take(index);
      final cancel = earlier.where((statement) => _isCancelOf(statement: statement, name: name)).firstOrNull;
      final reset = earlier.where((statement) => _isResetOf(statement: statement, name: name)).firstOrNull;
      if (cancel != null && reset != null) {
        skipped
          ..add(cancel)
          ..add(reset);
      }
    }
    return skipped;
  }

  static String? _subscribedField(Statement statement) {
    if (statement is! ExpressionStatement) return null;
    final expression = statement.expression;
    if (expression is! AssignmentExpression) return null;
    final value = expression.rightHandSide;
    final target = expression.leftHandSide;
    if (value is! MethodInvocation || !StreamListen.isListen(value) || target is! SimpleIdentifier) return null;
    return target.name;
  }

  static bool _isCancelOf({required Statement statement, required String name}) {
    if (statement is! ExpressionStatement) return false;
    var expression = statement.expression;
    if (expression is AwaitExpression) {
      expression = expression.expression;
    }
    final target = expression is MethodInvocation ? expression.target : null;
    return expression is MethodInvocation &&
        expression.methodName.name == 'cancel' &&
        target is SimpleIdentifier &&
        target.name == name;
  }

  static bool _isResetOf({required Statement statement, required String name}) {
    if (statement is! ExpressionStatement) return false;
    final expression = statement.expression;
    final target = expression is AssignmentExpression ? expression.leftHandSide : null;
    return expression is AssignmentExpression &&
        expression.rightHandSide is NullLiteral &&
        target is SimpleIdentifier &&
        target.name == name;
  }
}
