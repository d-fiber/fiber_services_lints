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
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:fiber_services_lints/src/analysis/services/stream_listen.dart';

/// Code of a member of a service moved into a new method of its extension:
/// the text of that method, and the call that replaces the code.
///
/// ```dart
/// _database = await ServicesTables.open();
///
/// // becomes the call
///
/// await openDatabase();
///
/// // to the method
///
/// Future<void> openDatabase() async => _database = await ServicesTables.open();
/// ```
///
/// The parameters and local variables the code reads become the parameters
/// of the method: one is positional, two or more are named. Nothing is
/// extracted when the code writes one of them, returns, breaks, continues,
/// uses `super`, a local function or a type parameter, or throws as its only
/// expression.
final class Extraction {
  /// The new method, indented for the extension.
  final String method;

  /// The call to the new method, such as `await openDatabase()`.
  final String call;

  /// Whether the call passes parameters or local variables, which exist
  /// only where the code was.
  final bool hasArguments;

  const Extraction._({required this.method, required this.call, this.hasArguments = false});

  /// Whether the call awaits the new method.
  bool get isAwaited => call.startsWith('await ');

  /// [expression] as a method [name] that returns its value.
  static Extraction? ofValue({required Expression expression, required String name, required String content}) {
    final captures = _Captures.of(<AstNode>[expression]);
    if (captures == null) return null;
    final signature = captures.signature(name);
    if (expression is AwaitExpression) {
      final future = expression.expression;
      final type = _typeOf(future.staticType);
      if (type == null || captures.isAsync(except: expression)) return null;
      final source = captures.textOf(start: future.offset, end: future.end, content: content);
      return Extraction._(
        method: _isNullableFuture(future.staticType)
            ? '  Future<void> $signature async => $source;'
            : '  ${_futureTextOf(future.staticType) ?? type} $signature => $source;',
        call: 'await ${captures.call(name)}',
        hasArguments: captures.variables.isNotEmpty,
      );
    }
    final type = _typeOf(expression.staticType);
    if (type == null) return null;
    if (captures.isAsync()) {
      return Extraction._(
        method:
            '  Future<$type> $signature async => ${captures.textOf(start: expression.offset, end: expression.end, content: content)};',
        call: 'await ${captures.call(name)}',
        hasArguments: captures.variables.isNotEmpty,
      );
    }
    return Extraction._(
      method:
          '  $type $signature => ${captures.textOf(start: expression.offset, end: expression.end, content: content)};',
      call: captures.call(name),
      hasArguments: captures.variables.isNotEmpty,
    );
  }

  /// [statement] as a method [name]; its call is a statement too.
  static Extraction? ofStatement({
    required ExpressionStatement statement,
    required String name,
    required String content,
  }) {
    final effect = ofEffect(expression: statement.expression, name: name, content: content);
    return effect == null
        ? null
        : Extraction._(method: effect.method, call: '${effect.call};', hasArguments: effect.hasArguments);
  }

  /// [expression], run for what it does rather than for its value, as a
  /// method [name], such as the body of `init() async => _xSub = ...listen(...)`.
  static Extraction? ofEffect({required Expression expression, required String name, required String content}) {
    if (expression is ThrowExpression) return null;
    if (expression is AwaitExpression) return ofValue(expression: expression, name: name, content: content);
    final captures = _Captures.of(<AstNode>[expression]);
    if (captures == null) return null;
    final signature = captures.signature(name);
    final source = captures.textOf(start: expression.offset, end: expression.end, content: content);
    if (captures.isAsync()) {
      return Extraction._(
        method: '  Future<void> $signature async => $source;',
        call: 'await ${captures.call(name)}',
        hasArguments: captures.variables.isNotEmpty,
      );
    }
    final type = expression.staticType;
    final isFuture =
        type != null && (type.isDartAsyncFuture || type.isDartAsyncFutureOr) && expression is! AssignmentExpression;
    final returned = isFuture ? _futureTextOf(type) ?? _typeOf(type) : 'void';
    if (returned == null) return null;
    if (isFuture && _isNullableFuture(type)) {
      return Extraction._(
        method: '  Future<void> $signature async => $source;',
        call: captures.call(name),
        hasArguments: captures.variables.isNotEmpty,
      );
    }
    return Extraction._(
      method: '  $returned $signature => $source;',
      call: captures.call(name),
      hasArguments: captures.variables.isNotEmpty,
    );
  }

  /// [statements], written one after another, as a method [name] whose call
  /// is a statement; one statement is written with `=>`.
  static Extraction? ofStatements({
    required List<Statement> statements,
    required String name,
    required String content,
  }) {
    if (statements.length == 1 && statements.single is ExpressionStatement) {
      return ofStatement(statement: statements.single as ExpressionStatement, name: name, content: content);
    }
    final captures = _Captures.of(statements);
    if (captures == null || statements.isEmpty) return null;
    final signature = captures.signature(name);
    final body = captures.textOf(
      start: _lineStartOf(content: content, offset: statements.first.offset),
      end: statements.last.end,
      content: content,
    );
    final isAsync = captures.isAsync();
    return Extraction._(
      method: '  ${isAsync ? 'Future<void>' : 'void'} $signature ${isAsync ? 'async ' : ''}{\n$body\n  }',
      call: '${isAsync ? 'await ' : ''}${captures.call(name)};',
      hasArguments: captures.variables.isNotEmpty,
    );
  }

  /// The name of a method that does [node]: `listenTo` and the stream when
  /// it subscribes to one, `log` and the message when it logs, the verb of
  /// the call and what it acts on otherwise, as `openDatabase` for
  /// `_database = await ServicesTables.open()` and `closeTasks` for
  /// `_tasks.close()`.
  static String nameOf(AstNode node) {
    final listen = _ListenFinder.firstIn(node);
    if (listen != null) return StreamListen.nameOf(listen);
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
    final read = 'read${StreamListen.capitalized(name)}';
    if (called == null) return read;
    final verb = called.replaceFirst(RegExp('^_+'), '');
    if (verb == name) return read;
    if (verb.toLowerCase().contains(name.toLowerCase())) return called.startsWith('_') ? verb : read;
    return '$verb${StreamListen.capitalized(name)}';
  }

  static String? _nameOfExpression(Expression expression) {
    final bare = _unwrapped(expression);
    if (bare is AssignmentExpression) {
      final target = bare.leftHandSide;
      final root = _rootNameOf(target);
      final isValue = switch (target) {
        PropertyAccess(:final propertyName) => propertyName.name == 'value',
        PrefixedIdentifier(:final identifier) => identifier.name == 'value',
        _ => false,
      };
      final verb = isValue || !_isStaticCall(bare.rightHandSide) ? 'set' : (_verbOf(bare.rightHandSide) ?? 'set');
      return '$verb${StreamListen.capitalized(root ?? '')}';
    }
    if (bare is InstanceCreationExpression) {
      final type = bare.constructorName.type.name.lexeme;
      final constructor = bare.constructorName.name?.name;
      return constructor == null ? 'create$type' : '$constructor$type';
    }
    final root = _rootNameOf(bare);
    if (bare is MethodInvocation) {
      final method = bare.methodName.name;
      if (root == 'log' && bare.target != null) return 'log${StreamListen.capitalized(method)}';
      if (root == 'analytika') {
        final event = bare.argumentList.arguments.firstOrNull;
        final eventName = event is InstanceCreationExpression ? event.constructorName.type.name.lexeme : '';
        return '$method$eventName';
      }
      final verb = (_verbOf(bare) ?? method).replaceFirst(RegExp('^_+'), '');
      return root == null || bare.target == null ? verb : '$verb${StreamListen.capitalized(root)}';
    }
    return _readNameOf(bare);
  }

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

  /// `read` and the last property [expression] reads past `.value`, as
  /// `readQuantity` for `_items.value[index].quantity`, or `read` and what
  /// it starts from, `readCount` for `_count.value`.
  static String? _readNameOf(Expression expression) {
    final root = _rootNameOf(expression);
    if (root == null) return null;
    final property = _lastPropertyOf(expression);
    if (property == null || property == root) return 'read${StreamListen.capitalized(root)}';
    final propertyName = StreamListen.capitalized(property);
    if (!_vagueProperties.contains(property)) return 'read$propertyName';
    final owner = _lastPropertyOf(_targetOf(expression)) ?? root;
    return 'read${StreamListen.capitalized(owner)}$propertyName';
  }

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
      propertyName.name == 'value' ? _lastPropertyOf(target) : propertyName.name,
    PrefixedIdentifier(:final identifier) => identifier.name == 'value' ? null : identifier.name,
    IndexExpression(:final target) => _lastPropertyOf(target),
    PostfixExpression(:final operand) => _lastPropertyOf(operand),
    ParenthesizedExpression(:final expression) => _lastPropertyOf(expression),
    _ => null,
  };

  /// Whether [expression] calls a constructor or a static method, such as
  /// `ServicesTables.open()`, rather than a member of a field, as
  /// `_clock.now()`: an assignment of the first is named after its verb,
  /// `openDatabase`, and of the second `set` and its target.
  static bool _isStaticCall(Expression expression) {
    final bare = _unwrapped(expression);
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
    final bare = _unwrapped(expression);
    if (bare is MethodInvocation) {
      final target = bare.target;
      if (bare.methodName.name == 'orThrow' && target != null) return _verbOf(target);
      return bare.methodName.name;
    }
    if (bare is InstanceCreationExpression) return 'create';
    return null;
  }

  /// The name [expression] starts from, `_items` for
  /// `_items.value[index]`.
  static String? rootNameOf(Expression? expression) => _rootNameOf(expression);

  static String? _rootNameOf(Expression? expression) => switch (expression) {
    SimpleIdentifier(:final name) => name,
    PrefixedIdentifier(:final prefix) => prefix.name,
    PropertyAccess(:final target) => _rootNameOf(target),
    MethodInvocation(:final target?) => _rootNameOf(target),
    MethodInvocation(:final methodName) => methodName.name,
    IndexExpression(:final target) => _rootNameOf(target),
    CascadeExpression(:final target) => _rootNameOf(target),
    ParenthesizedExpression(:final expression) => _rootNameOf(expression),
    AwaitExpression(:final expression) => _rootNameOf(expression),
    InstanceCreationExpression(:final constructorName) => constructorName.type.name.lexeme,
    _ => null,
  };

  static Expression _unwrapped(Expression expression) => switch (expression) {
    AwaitExpression(:final expression) => _unwrapped(expression),
    ParenthesizedExpression(:final expression) => _unwrapped(expression),
    _ => expression,
  };

  static String? _typeOf(DartType? type) {
    if (type == null || type is InvalidType || type is DynamicType) return null;
    return type.getDisplayString();
  }

  /// `Future<void>` for a future whose value nothing reads, such as the
  /// `Future<dynamic>` of `StreamController.close()`, or null for another
  /// type.
  static String? _futureTextOf(DartType? type) {
    if (type is! InterfaceType || !type.isDartAsyncFuture || type.typeArguments.length != 1) return null;
    final value = type.typeArguments.single;
    return value is DynamicType || value is VoidType ? 'Future<void>' : null;
  }

  /// Whether [type] is a future that may be null, such as the
  /// `Future<void>?` of `_xSub?.cancel()`: the method is then `async`, and
  /// returns a `Future<void>`.
  static bool _isNullableFuture(DartType? type) =>
      type is InterfaceType && type.isDartAsyncFuture && type.nullabilitySuffix == NullabilitySuffix.question;

  static int _lineStartOf({required String content, required int offset}) => content.lastIndexOf('\n', offset - 1) + 1;
}

/// The parameters and local variables a piece of code reads from outside
/// it, or null when it cannot leave its function.
final class _Captures extends RecursiveAstVisitor<void> {
  final int start;
  final int end;
  final List<VariableElement> variables = <VariableElement>[];
  final Map<VariableElement, DartType> _types = <VariableElement, DartType>{};
  final List<AwaitExpression> awaits = <AwaitExpression>[];

  /// The static members of the class read by their bare name, which an
  /// extension reads with the name of the class, `TaskServiceImpl._nextId`.
  final Map<SimpleIdentifier, String> statics = <SimpleIdentifier, String>{};
  int _functionDepth = 0;
  bool isBlocked = false;

  _Captures._({required this.start, required this.end});

  static _Captures? of(List<AstNode> nodes) {
    if (nodes.isEmpty) return null;
    final captures = _Captures._(start: nodes.first.offset, end: nodes.last.end);
    for (final node in nodes) {
      node.accept(captures);
    }
    return captures.isBlocked ? null : captures;
  }

  /// Whether the code awaits, outside [except] and the functions it
  /// declares.
  bool isAsync({AwaitExpression? except}) => awaits.any((entry) => entry != except);

  /// The code from [start] to [end] of [content], each static member of
  /// the class read with the name of its class.
  String textOf({required int start, required int end, required String content}) {
    final text = StringBuffer();
    var at = start;
    for (final MapEntry(key: identifier, value: owner) in statics.entries) {
      if (identifier.offset < start || identifier.end > end) continue;
      text
        ..write(content.substring(at, identifier.offset))
        ..write('$owner.');
      at = identifier.offset;
    }
    text.write(content.substring(at, end));
    return text.toString();
  }

  /// `name(parameters)`: one positional parameter, or named ones from two.
  String signature(String name) {
    final declared = <String>[
      for (final variable in variables) '${(_types[variable] ?? variable.type).getDisplayString()} ${variable.name}',
    ];
    if (declared.length < 2) return '$name(${declared.join()})';
    return '$name({${<String>[for (final entry in declared) 'required $entry'].join(', ')}})';
  }

  /// The call of [name] with the variables read.
  String call(String name) {
    if (variables.length < 2) return '$name(${variables.map((variable) => variable.name).join()})';
    return '$name(${<String>[for (final variable in variables) '${variable.name}: ${variable.name}'].join(', ')})';
  }

  @override
  void visitFunctionExpression(FunctionExpression node) {
    _functionDepth++;
    super.visitFunctionExpression(node);
    _functionDepth--;
  }

  @override
  void visitAwaitExpression(AwaitExpression node) {
    if (_functionDepth == 0) {
      awaits.add(node);
    }
    super.visitAwaitExpression(node);
  }

  @override
  void visitReturnStatement(ReturnStatement node) {
    if (_functionDepth == 0) {
      isBlocked = true;
    }
    super.visitReturnStatement(node);
  }

  @override
  void visitBreakStatement(BreakStatement node) {
    if (node.target == null || !_isInside(node.target!)) {
      isBlocked = true;
    }
  }

  @override
  void visitContinueStatement(ContinueStatement node) {
    if (node.target == null || !_isInside(node.target!)) {
      isBlocked = true;
    }
  }

  @override
  void visitSuperExpression(SuperExpression node) => isBlocked = true;

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final parent = node.parent;
    final element = parent is CompoundAssignmentExpression && _isTargetOf(node: node, parent: parent)
        ? (parent.writeElement ?? parent.readElement)
        : node.element;
    if (element != null && (element is LocalFunctionElement || element is TypeParameterElement)) {
      if (!_isDeclaredInside(element)) {
        isBlocked = true;
      }
      return;
    }
    if (_isBareStatic(node: node, element: element)) {
      statics[node] = element?.enclosingElement?.name ?? '';
      return;
    }
    if (element is! LocalVariableElement && element is! FormalParameterElement) return;
    final variable = element as VariableElement;
    if (_isDeclaredInside(variable)) return;
    if (parent is CompoundAssignmentExpression && _isTargetOf(node: node, parent: parent)) {
      isBlocked = true;
      return;
    }
    if (!variables.contains(variable)) {
      variables.add(variable);
      final type = node.staticType;
      if (type != null) {
        _types[variable] = type;
      }
      if (_hasTypeParameter(type ?? variable.type)) {
        isBlocked = true;
      }
    }
  }

  /// Whether [type] names a type parameter, such as the `T` of a generic
  /// method, which the new method does not declare.
  static bool _hasTypeParameter(DartType type) => switch (type) {
    TypeParameterType() => true,
    InterfaceType(:final typeArguments) => typeArguments.any(_hasTypeParameter),
    FunctionType(:final returnType, :final formalParameters) =>
      _hasTypeParameter(returnType) || formalParameters.any((parameter) => _hasTypeParameter(parameter.type)),
    _ => false,
  };

  /// Whether [node] reads a static member of a class by its bare name.
  static bool _isBareStatic({required SimpleIdentifier node, required Element? element}) {
    final isStatic = switch (element) {
      PropertyAccessorElement(:final isStatic) => isStatic,
      MethodElement(:final isStatic) => isStatic,
      FieldElement(:final isStatic) => isStatic,
      _ => false,
    };
    if (!isStatic || element?.enclosingElement is! InterfaceElement) return false;
    final parent = node.parent;
    return switch (parent) {
      PrefixedIdentifier(:final identifier) => identifier != node,
      PropertyAccess(:final propertyName) => propertyName != node,
      MethodInvocation(:final methodName, :final target) => methodName != node || target == null,
      _ => true,
    };
  }

  bool _isInside(AstNode node) => node.offset >= start && node.end <= end;

  bool _isDeclaredInside(Element element) {
    final offset = element.firstFragment.nameOffset;
    return offset != null && offset >= start && offset < end;
  }

  static bool _isTargetOf({required SimpleIdentifier node, required CompoundAssignmentExpression parent}) =>
      switch (parent) {
        AssignmentExpression(:final leftHandSide) => leftHandSide == node,
        PrefixExpression(:final operand) => operand == node,
        PostfixExpression(:final operand) => operand == node,
        _ => false,
      };
}

/// Finds the first subscription to a stream.
final class _ListenFinder extends RecursiveAstVisitor<void> {
  MethodInvocation? found;

  static MethodInvocation? firstIn(AstNode node) {
    final finder = _ListenFinder();
    node.accept(finder);
    return finder.found;
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (found != null) return;
    if (StreamListen.isListen(node)) {
      found = node;
      return;
    }
    super.visitMethodInvocation(node);
  }
}
