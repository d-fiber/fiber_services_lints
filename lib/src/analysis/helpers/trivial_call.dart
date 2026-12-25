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
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';

/// A call that does no work of its own: one method of a field of a service,
/// or of `log`, `analytika`, `jobs`, `events` or `daemon`, given only
/// values already at hand.
///
/// ```dart
/// _drafts.removeAt(index)
/// log.draft.discarded(id: id)
/// log.draft.created(id: draft.id)
/// jobs.backup.uploadBackup.add(task)
/// ```
///
/// The call is reached from a field of the service, or a getter of
/// `ServiceImpl`, through getters only, and each argument is a value, a
/// field of a value, such as `draft.id`, a literal or an enum value: no
/// closure, condition, operator, `await` or object built in place. Such a
/// call is written where it is needed, in an override too, rather than in a
/// helper of its own: `service_helper_inline` reports such a helper,
/// `service_overrides_call_extension` accepts the call.
final class TrivialCall {
  /// The call, without the `await` written before it.
  final MethodInvocation invocation;

  /// Whether the call is awaited.
  final bool isAwaited;

  const TrivialCall._({required this.invocation, required this.isAwaited});

  /// The trivial call [expression] is, `null` when it is none: a call of
  /// [service] whose values are those [isValue] accepts.
  static TrivialCall? of({
    required Expression expression,
    required ServiceDeclaration service,
    required bool Function(Element element) isValue,
  }) {
    var call = expression;
    var isAwaited = false;
    if (call is AwaitExpression) {
      call = call.expression;
      isAwaited = true;
    }
    if (call is! MethodInvocation || call.typeArguments != null || call.isCascaded) return null;
    final target = call.target;
    if (target == null || !_isReachedFromService(expression: target, service: service)) return null;
    for (final argument in call.argumentList.arguments) {
      final value = argument.argumentExpression;
      if (!isPlainValue(expression: value, isValue: isValue)) return null;
    }
    return TrivialCall._(invocation: call, isAwaited: isAwaited);
  }

  /// Whether [expression] is a value [isValue] accepts, a getter of one,
  /// a literal or an enum value.
  static bool isPlainValue({required Expression expression, required bool Function(Element element) isValue}) =>
      switch (expression) {
        BooleanLiteral() || IntegerLiteral() || DoubleLiteral() || NullLiteral() || SimpleStringLiteral() => true,
        SimpleIdentifier(:final element) => element != null && (isValue(element) || _isConstant(element)),
        PrefixedIdentifier(:final prefix, :final identifier) =>
          _isConstant(identifier.element) ||
              (isPlainValue(expression: prefix, isValue: isValue) && _isGetter(identifier)),
        PropertyAccess(:final target?, :final propertyName, :final operator) =>
          operator.type == TokenType.PERIOD &&
              isPlainValue(expression: target, isValue: isValue) &&
              _isGetter(propertyName),
        _ => false,
      };

  /// Whether [element] is a parameter or a local variable.
  static bool isLocal(Element element) => element is FormalParameterElement || element is LocalVariableElement;

  static bool _isReachedFromService({required Expression expression, required ServiceDeclaration service}) =>
      switch (expression) {
        SimpleIdentifier() => _isOwnField(element: expression.element, service: service),
        PrefixedIdentifier(:final prefix, :final identifier) =>
          _isOwnField(element: prefix.element, service: service) && _isGetter(identifier),
        PropertyAccess(:final target?, :final propertyName) =>
          target is! CascadeExpression &&
              _isReachedFromService(expression: target, service: service) &&
              _isGetter(propertyName),
        _ => false,
      };

  static bool _isOwnField({required Element? element, required ServiceDeclaration service}) {
    if (element is! PropertyAccessorElement || element.isStatic) return false;
    final variable = element.variable;
    if (variable is! FieldElement) return false;
    final owner = variable.enclosingElement;
    return owner == service.element || ServiceDeclaration.isFromFiberServices(variable);
  }

  static bool _isGetter(SimpleIdentifier name) {
    final element = name.element;
    return element is PropertyAccessorElement && !element.isStatic;
  }

  static bool _isConstant(Element? element) {
    final variable = element is PropertyAccessorElement ? element.variable : element;
    return variable is FieldElement && (variable.isEnumConstant || (variable.isStatic && variable.isConst)) ||
        variable is TopLevelVariableElement && variable.isConst;
  }

  /// The source of this call, without its `await`, each use of a parameter
  /// of [arguments] written as its argument.
  String sourceWith(Map<Element, String> arguments) {
    final uses = _ParameterUses(arguments.keys.toSet());
    invocation.accept(uses);
    final start = invocation.offset;
    final text = _text;
    final buffer = StringBuffer();
    var at = 0;
    for (final use in uses.found) {
      buffer
        ..write(text.substring(at, use.offset - start))
        ..write(arguments[use.element]);
      at = use.end - start;
    }
    buffer.write(text.substring(at));
    return '$buffer';
  }

  String get _text {
    final content = (invocation.root as CompilationUnit).declaredFragment?.source.contents.data;
    return content == null ? invocation.toSource() : content.substring(invocation.offset, invocation.end);
  }
}

/// The identifiers of [parameters] in a call.
final class _ParameterUses extends RecursiveAstVisitor<void> {
  final Set<Element> parameters;
  final List<SimpleIdentifier> found = <SimpleIdentifier>[];

  _ParameterUses(this.parameters);

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (node.parent is Label) return;
    if (parameters.contains(node.element)) found.add(node);
  }
}
