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
import 'package:analyzer/dart/element/type.dart';
import 'package:fiber_services_lints/src/analysis/events/event_declaration.dart';
import 'package:fiber_services_lints/src/analysis/streams/listener_name.dart';
import 'package:fiber_services_lints/src/analysis/syntax/expressions.dart';
import 'package:fiber_services_lints/src/analysis/text/letter_case.dart';
import 'package:fiber_services_lints/src/analysis/types/service_types.dart';
import 'package:fiber_services_lints/src/analysis/types/stream_types.dart';

/// The name of the method of the extension of a service that code moved
/// out of a member takes: `initializeDatabase` for
/// `await _database.initialize()`.
abstract final class ExtractedName {
  /// The properties that say little on their own, named with what they
  /// read: `readItemsLength` for `_items.length`, `readWinnerId` for
  /// `winner.id`.
  static const List<String> _vagueProperties = <String>[
    'length',
    'isEmpty',
    'isNotEmpty',
    'first',
    'last',
    'single',
    'keys',
    'values',
    'entries',
    'id',
    'name',
  ];

  /// The name of a method that does [node]: `listenTo` and the stream when
  /// it subscribes to one, `log` and the message when it logs, `enqueue`
  /// and the job when it adds one through `jobs`, the verb of
  /// the call and what it acts on otherwise, as `initializeDatabase` for
  /// `await _database.initialize()` and `closeTasks` for
  /// `_tasks.close()`.
  static String of(AstNode node) {
    final listen = _FirstListen.firstIn(node);
    if (listen != null) return ListenerName.of(listen);
    final name = switch (node) {
      ExpressionStatement(:final expression) => _nameOfExpression(expression),
      VariableDeclarationStatement(:final variables) when variables.variables.length == 1 => _nameOfVariable(
        variables.variables.single,
      ),
      ReturnStatement(:final expression?) => _nameOfExpression(expression),
      Expression() => _nameOfExpression(node),
      _ => null,
    };
    return name == null || name.isEmpty ? 'run' : name;
  }

  /// `read` and the variable, or the verb of its value and the variable,
  /// `findTask` for `final task = _tasks.find(id)`. A verb that already
  /// names the variable, `indexWhere` for `index`, gives `readIndex`, and
  /// a private function of the file, `_archiveNameOf` for `name`, its own
  /// name, `archiveNameOf`.
  static String? _nameOfVariable(VariableDeclaration variable) {
    final initializer = variable.initializer;
    final name = variable.name.lexeme;
    final called = initializer == null ? null : _verbOf(initializer);
    final read = 'read${LetterCase.capitalized(name)}';
    if (called == null) return read;
    final verb = called.replaceFirst(RegExp('^_+'), '');
    if (verb == name) return read;
    if (verb.toLowerCase().contains(name.toLowerCase())) return called.startsWith('_') ? verb : read;
    return '$verb${LetterCase.capitalized(name)}';
  }

  static String? _nameOfExpression(Expression expression) {
    final bare = Expressions.unwrapped(expression);
    final step = switch (bare) {
      PostfixExpression(:final operator) || PrefixExpression(:final operator) =>
        operator.lexeme == '++'
            ? 'increment'
            : operator.lexeme == '--'
            ? 'decrement'
            : null,
      _ => null,
    };
    final operand = switch (bare) {
      PostfixExpression(:final operand) => operand,
      PrefixExpression(:final operand) => operand,
      _ => null,
    };
    if (step != null) return '$step${LetterCase.capitalized(_bareNameOf(Expressions.rootNameOf(operand)))}';
    if (bare is AssignmentExpression && bare.operator.lexeme != '=') {
      final verb = switch (bare.operator.lexeme) {
        '+=' => 'increase',
        '-=' => 'decrease',
        _ => 'update',
      };
      return '$verb${LetterCase.capitalized(_bareNameOf(Expressions.rootNameOf(bare.leftHandSide)))}';
    }
    if (bare is AssignmentExpression) {
      final target = bare.leftHandSide;
      final root = Expressions.rootNameOf(target);
      final isValue = switch (target) {
        PropertyAccess(:final propertyName) => propertyName.name == 'value',
        PrefixedIdentifier(:final identifier) => identifier.name == 'value',
        _ => false,
      };
      final verb = isValue || !_isStaticCall(bare.rightHandSide) ? 'set' : (_verbOf(bare.rightHandSide) ?? 'set');
      return '$verb${LetterCase.capitalized(root ?? '')}';
    }
    if (bare is InstanceCreationExpression) {
      final type = bare.constructorName.type.name.lexeme;
      final constructor = bare.constructorName.name?.name;
      return constructor == null ? 'create$type' : '$constructor$type';
    }
    final root = Expressions.rootNameOf(bare);
    if (bare is MethodInvocation) {
      final method = bare.methodName.name;
      if (root == 'log' && bare.target != null) return 'log${LetterCase.capitalized(method)}';
      if ((method == 'set' || method == 'update') && ServiceTypes.isPreference(bare.target?.staticType)) {
        return 'save${LetterCase.capitalized(_bareNameOf(root))}';
      }
      if (root == 'analytika') {
        final event = bare.argumentList.arguments.firstOrNull;
        final eventName = event is InstanceCreationExpression ? event.constructorName.type.name.lexeme : '';
        return '$method$eventName';
      }
      if (root == 'jobs' && method == 'add') {
        final created = _createdTypeOf(bare.argumentList);
        if (created != null) return 'enqueue$created';
      }
      if (root == EventDeclaration.getter && method == 'send') {
        final created = _createdTypeOf(bare.argumentList);
        if (created != null) return 'send$created';
      }
      final verb = (_verbOf(bare) ?? method).replaceFirst(RegExp('^_+'), '');
      final target = bare.target;
      if (root == null || target == null) return verb;
      if (_isTypeName(target)) {
        final created = _createdTypeOf(bare.argumentList);
        return '$verb${created ?? LetterCase.capitalized(root)}';
      }
      if (_isStaticCall(target)) {
        final created = Expressions.unwrapped(target);
        final inner = created is InstanceCreationExpression
            ? created.constructorName.name?.name ?? created.constructorName.type.name.lexeme
            : _verbOf(target);
        return inner == null ? verb : '$verb${LetterCase.capitalized(inner)}';
      }
      final owner = _bareNameOf(root);
      if (!_overlaps(first: verb, second: owner)) return '$verb${LetterCase.capitalized(owner)}';
      final type = _typeNameOf(_rootExpressionOf(target));
      return type == null || _overlaps(first: verb, second: type) ? 'run${LetterCase.capitalized(verb)}' : '$verb$type';
    }
    return _readNameOf(bare);
  }

  /// Whether one of [first] and [second] holds the other, as `sync` and
  /// `syncer`: a name made of both says the same word twice.
  static bool _overlaps({required String first, required String second}) {
    final a = first.toLowerCase();
    final b = second.toLowerCase();
    return a.contains(b) || b.contains(a);
  }

  /// [name] without its leading `_`, such as `added` for `_added`.
  static String _bareNameOf(String? name) => (name ?? '').replaceFirst(RegExp('^_+'), '');

  /// Whether [expression] names a class, as `Jobs` in `Jobs.enqueue(...)`.
  static bool _isTypeName(Expression expression) => expression is Identifier && expression.element is InterfaceElement;

  /// The class the first argument of [arguments] creates, `UploadTask` for
  /// `enqueue(task: UploadTask(title))` or `add(UploadTask(title))`, or null.
  static String? _createdTypeOf(ArgumentList arguments) {
    final first = arguments.arguments.firstOrNull?.argumentExpression;
    return first is InstanceCreationExpression ? first.constructorName.type.name.lexeme : null;
  }

  /// The expression a chain of reads starts from, `_sync` for `_sync.tasks`.
  static Expression? _rootExpressionOf(Expression? expression) => switch (expression) {
    PropertyAccess(:final target) => _rootExpressionOf(target),
    PrefixedIdentifier(:final prefix) => prefix,
    MethodInvocation(:final target?) => _rootExpressionOf(target),
    IndexExpression(:final target) => _rootExpressionOf(target),
    ParenthesizedExpression(:final expression) => _rootExpressionOf(expression),
    _ => expression,
  };

  /// The name of the type of [expression] without `Service` or `Impl`,
  /// `Tasks` for a `TasksService`, or null.
  static String? _typeNameOf(Expression? expression) {
    final type = expression?.staticType;
    if (type is! InterfaceType) return null;
    final name = type.element.name?.replaceFirst(RegExp(r'(Service)?(Impl)?$'), '');
    return name == null || name.isEmpty ? null : name;
  }

  /// `read` and the last property [expression] reads past `.value`, as
  /// `readQuantity` for `_items.value[index].quantity`, or `read` and what
  /// it starts from, `readCount` for `_count.value`.
  static String? _readNameOf(Expression expression) {
    final root = Expressions.rootNameOf(expression);
    if (root == null) return null;
    final property = _lastPropertyOf(expression);
    if (property == null || property == root) return 'read${LetterCase.capitalized(root)}';
    final propertyName = LetterCase.capitalized(property);
    if (!_vagueProperties.contains(property)) return 'read$propertyName';
    final owner = _lastPropertyOf(_targetOf(expression)) ?? root;
    return 'read${LetterCase.capitalized(owner)}$propertyName';
  }

  /// Whether reading [property] reads what it is on, as `.value` and
  /// `.stream` of an observable: `readCounts` for `_counts.stream`.
  static bool _isTransparent(String property) => property == 'value' || property == 'stream';

  /// What the last property of [expression] is read on.
  static Expression? _targetOf(Expression expression) => switch (expression) {
    PropertyAccess(:final target) => target,
    PrefixedIdentifier(:final prefix) => prefix,
    PostfixExpression(:final operand) => _targetOf(operand),
    ParenthesizedExpression(:final expression) => _targetOf(expression),
    _ => null,
  };

  static String? _lastPropertyOf(Expression? expression) => switch (expression) {
    PropertyAccess(:final propertyName, :final target) =>
      _isTransparent(propertyName.name) ? _lastPropertyOf(target) : propertyName.name,
    PrefixedIdentifier(:final identifier) => _isTransparent(identifier.name) ? null : identifier.name,
    IndexExpression(:final target) => _lastPropertyOf(target),
    PostfixExpression(:final operand) => _lastPropertyOf(operand),
    ParenthesizedExpression(:final expression) => _lastPropertyOf(expression),
    _ => null,
  };

  /// Whether [expression] calls a constructor or a static method, such as
  /// `Version.parse(text)`, rather than a member of a field, as
  /// `_clock.now()`: an assignment of the first is named after its verb,
  /// `parseVersion` for `_version = Version.parse(text)`, and of the second
  /// `set` and its target.
  static bool _isStaticCall(Expression expression) {
    final bare = Expressions.unwrapped(expression);
    if (bare is InstanceCreationExpression) return true;
    if (bare is! MethodInvocation) return false;
    return switch (bare.target) {
      final Identifier target => target.element is InterfaceElement,
      final Expression target => _isStaticCall(target),
      null => false,
    };
  }

  /// The method of the last call of [expression], past `orThrow()`.
  static String? _verbOf(Expression expression) {
    final bare = Expressions.unwrapped(expression);
    if (bare is MethodInvocation) {
      final target = bare.target;
      if (bare.methodName.name == 'orThrow' && target != null) return _verbOf(target);
      return bare.methodName.name;
    }
    if (bare is InstanceCreationExpression) return 'create';
    return null;
  }
}

/// Finds the first subscription to a stream.
final class _FirstListen extends RecursiveAstVisitor<void> {
  MethodInvocation? found;

  static MethodInvocation? firstIn(AstNode node) {
    final finder = _FirstListen();
    node.accept(finder);
    return finder.found;
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (found != null) return;
    if (StreamTypes.isListen(node)) {
      found = node;
      return;
    }
    super.visitMethodInvocation(node);
  }
}
