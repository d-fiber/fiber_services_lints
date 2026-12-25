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
import 'package:fiber_services_lints/src/analysis/syntax/expressions.dart';

/// The parameters and local variables a piece of code reads from outside
/// it, or null when it cannot leave its function.
final class CapturedCode extends RecursiveAstVisitor<void> {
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

  CapturedCode._({required this.start, required this.end});

  /// What [nodes], written one after another, read from outside them, or
  /// null when they cannot leave their function.
  static CapturedCode? of(List<AstNode> nodes) {
    if (nodes.isEmpty) return null;
    final captures = CapturedCode._(start: nodes.first.offset, end: nodes.last.end);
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
    final element = parent is CompoundAssignmentExpression && Expressions.isTargetOf(node: node, parent: parent)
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
    if (parent is CompoundAssignmentExpression && Expressions.isTargetOf(node: node, parent: parent)) {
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
}
