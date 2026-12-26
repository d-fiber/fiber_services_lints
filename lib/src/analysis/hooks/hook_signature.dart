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
import 'package:analyzer/dart/element/type.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';

/// The form `initialize()` of a service takes from its body, of the three that
/// `Future<void> initialize()` of `ServiceImpl` allows:
///
/// ```dart
/// @override
/// Future<void> initialize() async => listenToNetwork(); // nothing is awaited
///
/// @override
/// Future<void> initialize() => loadVersion(); // one step is awaited
///
/// @override
/// Future<void> initialize() async { ... } // several steps are awaited
/// ```
///
/// A block that awaits nothing is `Future<void> initialize() async { ... }`,
/// or `Future<void> initialize() { ... }` when it returns a `Future`.
final class HookSignature {
  /// The return type every form of `initialize` takes.
  static const String type = 'Future<void>';
  static const String _awaitsNothing = 'it awaits nothing';

  /// The declaration of `initialize`.
  final MethodDeclaration method;

  /// Whether `initialize` takes `async`.
  final bool isAsync;

  /// The expression of the arrow `initialize` takes, or null when it keeps
  /// its block.
  final Expression? arrow;

  /// Why `initialize` takes that form, as a diagnostic says it.
  final String reason;

  const HookSignature._({required this.method, required this.isAsync, required this.arrow, required this.reason});

  /// The `initialize` of [service] that `ServiceImpl` declares and the class
  /// overrides, with the form its body asks for, or null when the class
  /// does not override it.
  static HookSignature? of(ServiceDeclaration service) {
    if (service.contract?.getMethod('initialize') != null) return null;
    final body = service.node.body;
    if (body is! BlockClassBody) return null;
    final method = body.members
        .whereType<MethodDeclaration>()
        .where(
          (member) =>
              member.name.lexeme == 'initialize' &&
              !member.isStatic &&
              !member.isGetter &&
              !member.isSetter &&
              member.parameters?.parameters.isEmpty == true,
        )
        .firstOrNull;
    if (method == null || method.body.isGenerator) return null;
    return formOf(method);
  }

  /// Whether `initialize` is written in the form its body asks for.
  bool get isWritten {
    final body = method.body;
    final written = method.returnType?.toSource() ?? '';
    final isArrowWritten = body is ExpressionFunctionBody;
    final arrowWritten = body is ExpressionFunctionBody ? body.expression : null;
    return written == type &&
        body.isAsynchronous == isAsync &&
        isArrowWritten == (arrow != null) &&
        (arrow == null || arrowWritten == arrow);
  }

  /// `initialize` as it is written, up to its body, such as
  /// `FutureOr<void> initialize() async`.
  String get written {
    final type = method.returnType?.toSource();
    return '${type == null ? '' : '$type '}initialize()${method.body.isAsynchronous ? ' async' : ''}';
  }

  /// `initialize` in the form it takes, its block written `{ ... }`.
  String get expected {
    final expression = arrow;
    if (expression != null) return '$type initialize()$_async => ${expression.toSource()};';
    return '$type initialize()$_async { ... }';
  }

  /// The text of `initialize` in the form it takes, from its return type to
  /// its end, taken from [content], the text of its file.
  String textIn(String content) {
    final expression = arrow;
    if (expression != null) {
      return '$type initialize()$_async => ${content.substring(expression.offset, expression.end)};';
    }
    final body = method.body as BlockFunctionBody;
    return '$type initialize()$_async ${content.substring(body.block.offset, body.block.end)}';
  }

  /// Whether the body awaits nothing and returns no `Future`.
  bool get isAwaitingNothing => reason == _awaitsNothing;

  String get _async => isAsync ? ' async' : '';

  /// The form [method], an `initialize` without parameters, takes from its
  /// body.
  static HookSignature formOf(MethodDeclaration method) {
    final body = method.body;
    if (body is ExpressionFunctionBody) {
      final expression = body.expression;
      final step = expression is AwaitExpression ? expression.expression : expression;
      final isFuture = _isFuture(step.staticType);
      return HookSignature._(
        method: method,
        isAsync: !isFuture,
        arrow: step,
        reason: isFuture ? 'it returns the Future of one step' : _awaitsNothing,
      );
    }
    if (body is! BlockFunctionBody) {
      return HookSignature._(method: method, isAsync: true, arrow: null, reason: _awaitsNothing);
    }
    final statements = body.block.statements;
    final single = statements.length == 1 ? statements.first : null;
    if (single is ExpressionStatement && single.expression is AwaitExpression) {
      return HookSignature._(
        method: method,
        isAsync: false,
        arrow: (single.expression as AwaitExpression).expression,
        reason: 'it awaits one step',
      );
    }
    final awaits = _Awaits();
    body.block.accept(awaits);
    if (awaits.isFound) {
      return HookSignature._(method: method, isAsync: true, arrow: null, reason: 'it awaits several steps');
    }
    final returns = _Returns();
    body.block.accept(returns);
    return HookSignature._(
      method: method,
      isAsync: !returns.isFuture,
      arrow: null,
      reason: returns.isFuture ? 'it returns a Future without awaiting it' : _awaitsNothing,
    );
  }

  static bool _isFuture(DartType? type) =>
      type is InterfaceType && (type.isDartAsyncFuture || type.isDartAsyncFutureOr);
}

/// Finds an `await`, or an `await for`, outside the functions written in a
/// body.
final class _Awaits extends RecursiveAstVisitor<void> {
  bool isFound = false;

  @override
  void visitAwaitExpression(AwaitExpression node) => isFound = true;

  @override
  void visitForStatement(ForStatement node) {
    if (node.awaitKeyword != null) isFound = true;
    super.visitForStatement(node);
  }

  @override
  void visitFunctionExpression(FunctionExpression node) {}
}

/// Finds a `return` of a `Future`, outside the functions written in a body.
final class _Returns extends RecursiveAstVisitor<void> {
  bool isFuture = false;

  @override
  void visitReturnStatement(ReturnStatement node) {
    final type = node.expression?.staticType;
    if (type is InterfaceType && (type.isDartAsyncFuture || type.isDartAsyncFutureOr)) isFuture = true;
  }

  @override
  void visitFunctionExpression(FunctionExpression node) {}
}
