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
import 'package:fiber_services_lints/src/analysis/services/event_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_scope.dart';
import 'package:fiber_services_lints/src/analysis/services/service_types.dart';
import 'package:fiber_services_lints/src/analysis/services/stream_listen.dart';

/// The name a helper of the extension of a service takes when its body is
/// one instruction that already says what it does, and what that
/// instruction does, for the message of a diagnostic.
///
/// | Body | Name |
/// | --- | --- |
/// | `_tasks.close()` | `closeTasks` |
/// | `_syncTimer?.cancel(); _syncTimer = null;` | `cancelSyncTimer` |
/// | `log.sync.synced(...)` | `logSynced` |
/// | `events.payments.paymentSucceeded.send(...)` | `sendPaymentSucceeded` |
/// | `_isDoneShown.set(isShown)`, `_isDoneShown.update(...)` on a preference | `saveIsDoneShown` |
/// | `_volume.value = volume`, `_isBusy.set(isBusy)`, `_volume = volume` with a parameter | `setVolume`, `setIsBusy` |
///
/// Any other body names its helper freely: `markBusy() => _isBusy.set(true)`
/// is one of two helpers that would both be `setIsBusy`.
final class HelperName {
  /// The name the helper takes.
  final String name;

  /// What its body does, such as `closes '_tasks'`.
  final String does;

  const HelperName._({required this.name, required this.does});

  /// The name of [method], or null when its body is not one of the
  /// instructions of the table.
  static HelperName? of(MethodDeclaration method) {
    if (method.isGetter || method.isSetter || method.isOperator || method.isStatic) return null;
    final expressions = _expressionsOf(method.body);
    if (expressions == null) return null;
    if (expressions.length == 2) return _cancelOf(first: expressions.first, second: expressions.last);
    if (expressions.length != 1) return null;
    final expression = _unwrapped(expressions.single);
    return switch (expression) {
      MethodInvocation() =>
        _callOf(expression) ??
            _observableSetOf(call: expression, method: method) ??
            _cancelOf(first: expression, second: null),
      AssignmentExpression() => _setterOf(assignment: expression, method: method),
      _ => null,
    };
  }

  static HelperName? _callOf(MethodInvocation call) {
    final method = call.methodName.name;
    final target = call.target;
    if (target is SimpleIdentifier && method == 'close' && call.argumentList.arguments.isEmpty && _isField(target)) {
      return HelperName._(name: 'close${_capitalized(target.name)}', does: "closes '${target.name}'");
    }
    if (target is SimpleIdentifier &&
        (method == 'set' || method == 'update') &&
        ServiceTypes.isPreference(target.staticType)) {
      return HelperName._(name: 'save${_capitalized(target.name)}', does: "saves the preference '${target.name}'");
    }
    final group = switch (target) {
      PrefixedIdentifier(:final prefix) when prefix.name == 'log' => prefix,
      PropertyAccess(target: SimpleIdentifier(name: 'log')) => target,
      _ => null,
    };
    if (group != null) return HelperName._(name: 'log${_capitalized(method)}', does: "logs '$method'");
    return _sendOf(call);
  }

  /// `events.<folders>.<event>.send(...)`, which sends the event of the
  /// file.
  static HelperName? _sendOf(MethodInvocation call) {
    final target = call.target;
    final event = switch (target) {
      PropertyAccess(:final propertyName) => propertyName.name,
      PrefixedIdentifier(:final identifier) => identifier.name,
      _ => null,
    };
    if (call.methodName.name != 'send' || target == null || event == null || !_isEventsPath(target)) return null;
    return HelperName._(name: 'send${_capitalized(event)}', does: "sends '$event'");
  }

  /// Whether [expression] is a chain of getters that starts with `events`.
  static bool _isEventsPath(Expression expression) => switch (expression) {
    SimpleIdentifier() => EventDeclaration.isEventsGetter(expression),
    PrefixedIdentifier(:final prefix) => EventDeclaration.isEventsGetter(prefix),
    PropertyAccess(:final target?) => _isEventsPath(target),
    _ => false,
  };

  /// `_xTimer?.cancel();` alone or followed by `_xTimer = null;`, on a
  /// field that keeps a `Timer` or is named after one.
  static HelperName? _cancelOf({required Expression first, required Expression? second}) {
    final cancel = _unwrapped(first);
    if (cancel is! MethodInvocation || cancel.methodName.name != 'cancel' || cancel.argumentList.arguments.isNotEmpty) {
      return null;
    }
    final target = cancel.target;
    final isTimer =
        target is SimpleIdentifier &&
        (ServiceScope.isDartType(target.staticType, 'Timer') || target.name.endsWith('Timer'));
    if (target is! SimpleIdentifier || !_isField(target) || !isTimer) return null;
    if (second != null) {
      final reset = _unwrapped(second);
      final isReset =
          reset is AssignmentExpression &&
          reset.operator.lexeme == '=' &&
          reset.rightHandSide is NullLiteral &&
          reset.leftHandSide is SimpleIdentifier &&
          (reset.leftHandSide as SimpleIdentifier).name == target.name;
      if (!isReset) return null;
    }
    return HelperName._(name: 'cancel${_capitalized(target.name)}', does: "cancels '${target.name}'");
  }

  /// `_x.value = x` on an observable, or `_x = x` on a field, where `x`
  /// is a parameter of [method].
  static HelperName? _setterOf({required AssignmentExpression assignment, required MethodDeclaration method}) {
    if (assignment.operator.lexeme != '=') return null;
    final value = assignment.rightHandSide;
    if (value is! SimpleIdentifier || value.element is! FormalParameterElement) return null;
    final parameters = method.parameters?.parameters ?? const <FormalParameter>[];
    if (parameters.length != 1) return null;
    final target = assignment.leftHandSide;
    final SimpleIdentifier field;
    if (target is SimpleIdentifier) {
      field = target;
      if (!_isWrittenField(assignment)) return null;
    } else if (target is PrefixedIdentifier && target.identifier.name == 'value') {
      field = target.prefix;
      if (!_isField(field) || !ServiceTypes.isMutableObservable(field.staticType)) return null;
    } else {
      return null;
    }
    return HelperName._(name: 'set${_capitalized(field.name)}', does: "sets '${field.name}'");
  }

  /// `_x.set(x)` on an observable, where `x` is the one parameter of
  /// [method], which sets the observable as `_x.value = x` does.
  static HelperName? _observableSetOf({required MethodInvocation call, required MethodDeclaration method}) {
    final target = call.target;
    final arguments = call.argumentList.arguments;
    if (call.methodName.name != 'set' || target is! SimpleIdentifier || arguments.length != 1) return null;
    final value = arguments.single;
    if (value is! SimpleIdentifier || value.element is! FormalParameterElement) return null;
    final parameters = method.parameters?.parameters ?? const <FormalParameter>[];
    if (parameters.length != 1) return null;
    if (!_isField(target) || !ServiceTypes.isMutableObservable(target.staticType)) return null;
    return HelperName._(name: 'set${_capitalized(target.name)}', does: "sets '${target.name}'");
  }

  static List<Expression>? _expressionsOf(FunctionBody body) => switch (body) {
    ExpressionFunctionBody(:final expression) => <Expression>[expression],
    BlockFunctionBody(:final block) when block.statements.every((statement) => statement is ExpressionStatement) =>
      <Expression>[for (final statement in block.statements.cast<ExpressionStatement>()) statement.expression],
    _ => null,
  };

  static Expression _unwrapped(Expression expression) => switch (expression) {
    AwaitExpression(:final expression) => _unwrapped(expression),
    ParenthesizedExpression(:final expression) => _unwrapped(expression),
    _ => expression,
  };

  /// Whether [identifier] reads an instance field of a class.
  static bool _isField(SimpleIdentifier identifier) {
    final element = identifier.element;
    final variable = element is PropertyAccessorElement ? element.variable : element;
    return variable is FieldElement && !variable.isStatic;
  }

  static bool _isWrittenField(AssignmentExpression assignment) {
    final element = assignment.writeElement;
    final variable = element is PropertyAccessorElement ? element.variable : element;
    return variable is FieldElement && !variable.isStatic;
  }

  /// [name] without its leading `_`, its first letter in capital.
  static String _capitalized(String name) => StreamListen.capitalized(name.replaceFirst(RegExp('^_+'), ''));
}
