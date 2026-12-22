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
import 'package:fiber_services_lints/src/analysis/services/implementation_members.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_extension.dart';
import 'package:fiber_services_lints/src/analysis/services/service_types.dart';
import 'package:fiber_services_lints/src/analysis/services/stream_listen.dart';
import 'package:fiber_services_lints/src/analysis/services/trivial_call.dart';

/// Work written directly in an override of a service, rather than called
/// from its extension: what `service_overrides_call_extension` reports.
///
/// An override only orchestrates: it calls the members of the unnamed
/// extension of the service, with its parameters, its local variables,
/// `if`, `return`, `throw` and literals. Anything that does the work itself
/// is found here:
///
/// ```dart
/// @override
/// Future<void> init() async {
///   _database = await ServicesTables.open(); // the field '_database', the static member 'ServicesTables.open'
///   reload(); // a member of the extension
///   log.task.loaded(count: _tasks.value.length); // 'log', the field '_tasks'
/// }
/// ```
///
/// A constructor thrown as an `Error` or an `Exception`, a `const`
/// constructor, an enum value and a `static const` are written in place,
/// as literals are. A getter that only exposes a field, `=> _tasks` or
/// `=> _tasks.observable()`, is not read. A statement that is a
/// [TrivialCall] on the parameters and local variables of the override,
/// `_drafts.removeAt(index);` or `log.draft.discarded(id: id);`, is no
/// work either: `service_helper_inline` writes it there.
final class OverrideWork {
  /// The names of the getters of `ServiceImpl` that write or read outside
  /// the service, which a diagnostic names as they are.
  static const List<String> tools = <String>['log', 'analytika', 'daemon', 'events', 'permissions'];

  /// Where the work is written.
  final AstNode node;

  /// What the work uses, as a diagnostic says it, such as
  /// `the field '_database'`.
  final String label;

  /// The override that writes it.
  final MethodDeclaration member;

  /// The innermost statement that holds [node], or the expression of an
  /// arrow body.
  final AstNode statement;

  const OverrideWork._({required this.node, required this.label, required this.member, required this.statement});

  /// The work written in the overrides of [service], declared in [unit], in
  /// the order of the file; empty when the service is not annotated with
  /// `@Service()` or does not extend `ServiceImpl`.
  static List<OverrideWork> of({required ServiceDeclaration service, required CompilationUnit unit}) {
    if (!service.isAnnotated || !service.isExtendingServiceImpl) return const <OverrideWork>[];
    final members = ImplementationMembers.of(service: service, unit: unit);
    if (members == null) return const <OverrideWork>[];
    final extension = ServiceExtension(service: service, unit: unit, content: '');
    final work = <OverrideWork>[];
    for (final member in members.members) {
      if (member is! MethodDeclaration || !members.isOverride(member) || _isExposingField(member)) continue;
      if (_isTrivialArrow(member: member, service: service)) continue;
      member.body.accept(_Finder(member: member, extension: extension, service: service, work: work));
    }
    return work;
  }

  /// The first work of each statement, which a diagnostic reports, so a
  /// statement is extracted once.
  static List<OverrideWork> firstOfEachStatement(List<OverrideWork> work) {
    final seen = <AstNode>{};
    final sorted = <OverrideWork>[...work]
      ..sort((a, b) {
        final byOffset = a.node.offset.compareTo(b.node.offset);
        return byOffset != 0 ? byOffset : a.node.length.compareTo(b.node.length);
      });
    return <OverrideWork>[
      for (final entry in sorted)
        if (seen.add(entry.statement)) entry,
    ];
  }

  static bool _isTrivialArrow({required MethodDeclaration member, required ServiceDeclaration service}) {
    final body = member.body;
    return body is ExpressionFunctionBody &&
        member.returnType?.toSource() == 'void' &&
        TrivialCall.of(expression: body.expression, service: service, isValue: TrivialCall.isLocal) != null;
  }

  static bool _isExposingField(MethodDeclaration member) {
    final body = member.body;
    if (!member.isGetter || body is! ExpressionFunctionBody) return false;
    final expression = body.expression;
    if (expression is SimpleIdentifier) return true;
    return expression is MethodInvocation &&
        (expression.methodName.name == 'observable' || expression.methodName.name == 'toObservable') &&
        expression.argumentList.arguments.isEmpty &&
        expression.target is SimpleIdentifier;
  }
}

/// Finds the work of one override.
final class _Finder extends RecursiveAstVisitor<void> {
  final MethodDeclaration member;
  final ServiceExtension extension;
  final ServiceDeclaration service;
  final List<OverrideWork> work;

  _Finder({required this.member, required this.extension, required this.service, required this.work});

  @override
  void visitExpressionStatement(ExpressionStatement node) {
    if (TrivialCall.of(expression: node.expression, service: service, isValue: TrivialCall.isLocal) != null) return;
    super.visitExpressionStatement(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (node.inDeclarationContext() || node.parent is Label || _isQualified(node)) return;
    final label = _labelOf(node: node, element: _elementOf(node));
    if (label != null) {
      _add(node: node, label: label);
    }
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    if (StreamListen.isStream(node.propertyName.name, node.staticType)) {
      _add(node: node.propertyName, label: "'.stream'");
    }
    super.visitPropertyAccess(node);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    if (StreamListen.isStream(node.identifier.name, node.staticType)) {
      _add(node: node.identifier, label: "'.stream'");
    }
    final element = node.identifier.element;
    final label = element is ConstructorElement ? null : _staticLabelOf(element);
    if (label != null) {
      _add(node: node, label: label);
    }
    super.visitPrefixedIdentifier(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (StreamListen.isListen(node)) {
      _add(node: node.methodName, label: "'.listen'");
    }
    final target = node.target;
    if (target != null && target is! ThisExpression && target is! SuperExpression) {
      final label = _staticLabelOf(node.methodName.element);
      if (label != null) {
        _add(node: node.methodName, label: label);
      }
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    final target = node.leftHandSide;
    final name = switch (target) {
      PropertyAccess(:final propertyName) => propertyName.name,
      PrefixedIdentifier(:final identifier) => identifier.name,
      _ => null,
    };
    if (name == 'value') {
      _add(node: target, label: "'.value ='");
    }
    super.visitAssignmentExpression(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (!node.isConst && !_isThrownError(node)) {
      _add(node: node.constructorName, label: "the constructor '${node.constructorName.toSource()}'");
    }
    super.visitInstanceCreationExpression(node);
  }

  void _add({required AstNode node, required String label}) =>
      work.add(OverrideWork._(node: node, label: label, member: member, statement: _statementOf(node)));

  AstNode _statementOf(AstNode node) {
    for (AstNode? current = node; current != null; current = current.parent) {
      if (current is Statement) return current;
      final parent = current.parent;
      if (parent is ExpressionFunctionBody && parent.parent == member) return current;
    }
    return member.body;
  }

  String? _labelOf({required SimpleIdentifier node, required Element? element}) {
    if (element == null || extension.isMember(element)) return null;
    final staticLabel = _staticLabelOf(element);
    if (staticLabel != null) return staticLabel;
    final variable = element is PropertyAccessorElement ? element.variable : element;
    if (variable is FieldElement && !variable.isStatic) {
      final name = node.name;
      if (OverrideWork.tools.contains(name) && ServiceDeclaration.isFromFiberServices(variable)) return "'$name'";
      return variable.isOriginGetterSetter ? "the getter '$name'" : "the field '$name'";
    }
    if (element.library != service.element.library) return null;
    if (variable is TopLevelVariableElement) {
      if (variable.isConst) return null;
      return ServiceTypes.isPreference(variable.type)
          ? "the preference '${node.name}'"
          : "the top-level variable '${node.name}'";
    }
    if (element is TopLevelFunctionElement) return "the function '${node.name}'";
    return null;
  }

  static String? _staticLabelOf(Element? element) {
    final variable = element is PropertyAccessorElement ? element.variable : element;
    final owner = element?.enclosingElement;
    if (variable is FieldElement) {
      if (!variable.isStatic || variable.isEnumConstant || variable.isConst) return null;
    } else if (element is! MethodElement || !element.isStatic) {
      return null;
    }
    return "the static member '${owner?.name}.${variable?.name}'";
  }

  static Element? _elementOf(SimpleIdentifier node) {
    final parent = node.parent;
    if (parent is CompoundAssignmentExpression && _isTargetOf(node: node, parent: parent)) {
      return parent.writeElement ?? parent.readElement;
    }
    return node.element;
  }

  static bool _isTargetOf({required SimpleIdentifier node, required CompoundAssignmentExpression parent}) =>
      switch (parent) {
        AssignmentExpression(:final leftHandSide) => leftHandSide == node,
        PrefixExpression(:final operand) => operand == node,
        PostfixExpression(:final operand) => operand == node,
        _ => false,
      };

  static bool _isQualified(SimpleIdentifier node) {
    final parent = node.parent;
    return switch (parent) {
      PrefixedIdentifier(:final identifier) => identifier == node,
      PropertyAccess(:final propertyName, :final target) => propertyName == node && target is! ThisExpression,
      MethodInvocation(:final methodName, :final target) =>
        methodName == node && target != null && target is! ThisExpression,
      ConstructorName() || NamedType() => true,
      _ => false,
    };
  }

  static bool _isThrownError(InstanceCreationExpression node) {
    AstNode? parent = node.parent;
    while (parent is ParenthesizedExpression) {
      parent = parent.parent;
    }
    final type = node.staticType;
    if (parent is! ThrowExpression || type is! InterfaceType) return false;
    return <InterfaceType>[type, ...type.allSupertypes].any(
      (candidate) =>
          candidate.element.library.isDartCore && const <String>['Error', 'Exception'].contains(candidate.element.name),
    );
  }
}
