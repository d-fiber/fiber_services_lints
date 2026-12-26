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
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A function of a service file that converts a model of the package to
/// JSON or back by hand, with the private constants of the keys it alone
/// reads.
final class JsonByHand {
  /// The function or the method.
  final Declaration node;

  /// Its name, where a diagnostic goes.
  final String name;

  /// The model it converts, such as `Cost`.
  final String model;

  /// Whether it writes the model as JSON, rather than reads it from JSON.
  final bool isWriting;

  /// The private constants of the keys that only these functions read.
  final List<String> keys;

  const JsonByHand._({
    required this.node,
    required this.name,
    required this.model,
    required this.isWriting,
    required this.keys,
  });

  /// The conversions written by hand in [unit], a file of [source], in the
  /// order of the file.
  ///
  /// A function writes a model as JSON when it takes one model of the
  /// package and builds a map or a list it returns as `Object?`, `Map` or
  /// `List`. It reads a model from JSON when it takes an `Object?` or a
  /// `Map` and returns a model of the package, reading keys of a map or
  /// testing the JSON against `Map`. A call to the `fromJson` or the
  /// `toJson` of the model is no conversion by hand.
  static List<JsonByHand> inUnit({required CompilationUnit unit, required ServiceSource source}) {
    final candidates = <_Candidate>[
      for (final declaration in unit.declarations)
        if (declaration is FunctionDeclaration)
          ?_Candidate.of(
            node: declaration,
            name: declaration.name.lexeme,
            parameters: declaration.functionExpression.parameters,
            returned: declaration.declaredFragment?.element.returnType,
            body: declaration.functionExpression.body,
            source: source,
          )
        else if (declaration is ClassDeclaration || declaration is ExtensionDeclaration)
          for (final member in _membersOf(declaration))
            if (member is MethodDeclaration && !member.isGetter && !member.isSetter)
              ?_Candidate.of(
                node: member,
                name: member.name.lexeme,
                parameters: member.parameters,
                returned: member.declaredFragment?.element.returnType,
                body: member.body,
                source: source,
              ),
    ];
    if (candidates.isEmpty) return const <JsonByHand>[];
    final keys = _keysOnlyIn(unit: unit, nodes: candidates.map<AstNode>((candidate) => candidate.node).toList());
    return candidates
        .map(
          (candidate) => JsonByHand._(
            node: candidate.node,
            name: candidate.name,
            model: candidate.model,
            isWriting: candidate.isWriting,
            keys: <String>[
              for (final key in keys)
                if (_reads(node: candidate.node, name: key)) key,
            ],
          ),
        )
        .toList();
  }

  static List<ClassMember> _membersOf(CompilationUnitMember declaration) {
    final body = switch (declaration) {
      ClassDeclaration(:final body) => body,
      ExtensionDeclaration(:final body) => body,
      _ => null,
    };
    return body is BlockClassBody ? body.members : const <ClassMember>[];
  }

  /// The private top-level `const` strings of [unit] that only [nodes]
  /// read.
  static List<String> _keysOnlyIn({required CompilationUnit unit, required List<AstNode> nodes}) {
    final keys = <String>[];
    for (final declaration in unit.declarations) {
      if (declaration is! TopLevelVariableDeclaration || !declaration.variables.isConst) continue;
      for (final variable in declaration.variables.variables) {
        final name = variable.name.lexeme;
        if (!name.startsWith('_') || !(variable.declaredFragment?.element.type.isDartCoreString ?? false)) continue;
        final readers = _Readers(name);
        unit.accept(readers);
        final isOnlyThere =
            readers.found.isNotEmpty &&
            readers.found.every((read) => nodes.any((node) => read.thisOrAncestorMatching((n) => n == node) != null));
        if (isOnlyThere) keys.add(name);
      }
    }
    return keys;
  }

  static bool _reads({required AstNode node, required String name}) {
    final readers = _Readers(name);
    node.accept(readers);
    return readers.found.isNotEmpty;
  }
}

/// A function that may convert a model by hand, before its keys are read.
final class _Candidate {
  final Declaration node;
  final String name;
  final String model;
  final bool isWriting;

  const _Candidate({required this.node, required this.name, required this.model, required this.isWriting});

  static _Candidate? of({
    required Declaration node,
    required String name,
    required FormalParameterList? parameters,
    required DartType? returned,
    required FunctionBody body,
    required ServiceSource source,
  }) {
    final list = parameters?.parameters;
    if (list == null || list.length != 1 || returned == null) return null;
    final taken = list.first.declaredFragment?.element.type;
    if (taken == null) return null;
    final shapes = _Shapes();
    body.accept(shapes);
    final takenModel = _modelOf(type: taken, source: source);
    if (takenModel != null && _isJson(returned) && shapes.isBuilt) {
      return _Candidate(node: node, name: name, model: takenModel, isWriting: true);
    }
    final returnedModel = _modelOf(type: _valueOf(returned), source: source);
    if (returnedModel != null && _isJson(taken) && shapes.isRead) {
      return _Candidate(node: node, name: name, model: returnedModel, isWriting: false);
    }
    return null;
  }

  /// The name of the class of the package [type] is, or null.
  static String? _modelOf({required DartType type, required ServiceSource source}) {
    if (type is! InterfaceType) return null;
    final element = type.element;
    if (element is! ClassElement || !source.isOwnHandWritten(element)) return null;
    return element.name;
  }

  /// The value of a `Future` [type], or [type].
  static DartType _valueOf(DartType type) =>
      type is InterfaceType && type.isDartAsyncFuture && type.typeArguments.length == 1
      ? type.typeArguments.first
      : type;

  /// Whether [type] is what JSON is held in: `Object`, `dynamic`, a `Map`
  /// or a `List`.
  ///
  /// A `List` or a `Map` holds JSON only when its elements, or its keys and
  /// values, are JSON too: a `List<SettingsNotice>` is a list of models,
  /// not JSON.
  static bool _isJson(DartType type) {
    if (type is DynamicType || type.isDartCoreObject) return true;
    if (type is! InterfaceType || !(type.isDartCoreMap || type.isDartCoreList)) return false;
    return type.typeArguments.every(_isJsonValue);
  }

  /// Whether [type] is a value JSON holds: `Object`, `dynamic`, a `String`,
  /// a number, a `bool`, or a `List` or a `Map` of them.
  static bool _isJsonValue(DartType type) =>
      type is DynamicType ||
      type.isDartCoreObject ||
      type.isDartCoreString ||
      type.isDartCoreNum ||
      type.isDartCoreInt ||
      type.isDartCoreDouble ||
      type.isDartCoreBool ||
      _isJson(type);
}

/// What a body does with JSON: builds a map or a list, reads keys of a map,
/// or tests a value against `Map`.
final class _Shapes extends RecursiveAstVisitor<void> {
  bool isBuilt = false;
  bool isRead = false;

  @override
  void visitSetOrMapLiteral(SetOrMapLiteral node) {
    if (node.isMap) isBuilt = true;
    super.visitSetOrMapLiteral(node);
  }

  @override
  void visitListLiteral(ListLiteral node) {
    isBuilt = true;
    super.visitListLiteral(node);
  }

  @override
  void visitIndexExpression(IndexExpression node) {
    if (node.realTarget.staticType?.isDartCoreMap ?? false) isRead = true;
    super.visitIndexExpression(node);
  }

  @override
  void visitIsExpression(IsExpression node) {
    if (node.type.type?.isDartCoreMap ?? false) isRead = true;
    super.visitIsExpression(node);
  }

  @override
  void visitAsExpression(AsExpression node) {
    if (node.type.type?.isDartCoreMap ?? false) isRead = true;
    super.visitAsExpression(node);
  }
}

/// Finds the identifiers named [name].
final class _Readers extends RecursiveAstVisitor<void> {
  final String name;
  final List<SimpleIdentifier> found = <SimpleIdentifier>[];

  _Readers(this.name);

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (node.name == name && !node.inDeclarationContext()) found.add(node);
    super.visitSimpleIdentifier(node);
  }
}
