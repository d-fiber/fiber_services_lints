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

import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_services_lints/src/analysis/services/dependency_name.dart';

/// The quick fix of `service_dependency_name`: renames the field of a
/// dependency after the getter of its service, with the `this._x` of the
/// constructor and every use in the file. A named `this._x` is passed as
/// `x:`, so the label of each call of the constructor in the package
/// follows, such as `SyncServiceImpl(tasks: tasks)` in a test bed.
///
/// ```dart
/// final TaskService _tasks;
///
/// SyncServiceImpl(this._tasks);
///
/// // becomes
///
/// final TaskService _task;
///
/// SyncServiceImpl(this._task);
/// ```
///
/// A name already written in the file is left alone, so that the rename
/// never makes a use point to another member.
final class RenameServiceDependency extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.renameServiceDependency',
    DartFixKindPriority.standard,
    'Name the field after its service',
  );

  /// The fix for the diagnostic of [context].
  RenameServiceDependency({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.automatically;

  @override
  FixKind get fixKind => kind;

  @override
  FixKind get multiFixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final variable = node.thisOrAncestorOfType<VariableDeclaration>();
    final field = variable?.declaredFragment?.element;
    if (variable == null || field is! FieldElement) return;
    final name = DependencyName.of(field.type);
    if (name == null || name == variable.name.lexeme) return;
    if (RegExp('(?<![\\w\$])${RegExp.escape(name)}(?![\\w\$])').hasMatch(unitResult.content)) return;
    final uses = _Uses(field);
    unitResult.unit.accept(uses);
    final labels = <String, List<Token>>{};
    for (final parameter in uses.named) {
      final label = parameter.name.lexeme.replaceFirst(RegExp('^_+'), '');
      final constructor = parameter.thisOrAncestorOfType<ConstructorDeclaration>()?.declaredFragment?.element;
      if (constructor == null) continue;
      for (final unit in await _units(constructor)) {
        final calls = _Labels(constructor: constructor, label: label);
        unit.unit.accept(calls);
        labels.putIfAbsent(unit.path, () => <Token>[]).addAll(calls.found);
      }
    }
    final newLabel = name.replaceFirst(RegExp('^_+'), '');
    await builder.addDartFileEdit(file, (builder) {
      builder.addSimpleReplacement(SourceRange(variable.name.offset, variable.name.length), name);
      for (final use in uses.found) {
        builder.addSimpleReplacement(SourceRange(use.offset, use.length), name);
      }
      for (final label in labels[file] ?? const <Token>[]) {
        builder.addSimpleReplacement(SourceRange(label.offset, label.length), newLabel);
      }
    });
    for (final entry in labels.entries) {
      if (entry.key == file || entry.value.isEmpty) continue;
      await builder.addDartFileEdit(entry.key, (builder) {
        for (final label in entry.value) {
          builder.addSimpleReplacement(SourceRange(label.offset, label.length), newLabel);
        }
      });
    }
  }

  /// The resolved files of the package that name the class of
  /// [constructor], the file of the diagnostic first.
  Future<List<ResolvedUnitResult>> _units(ConstructorElement constructor) async {
    final units = <ResolvedUnitResult>[unitResult];
    final session = unitResult.session;
    final provider = session.resourceProvider;
    final className = constructor.enclosingElement.name;
    for (final path in session.analysisContext.contextRoot.analyzedFiles()) {
      if (!path.endsWith('.dart') || path == unitResult.path) continue;
      final String content;
      try {
        content = provider.getFile(path).readAsStringSync();
      } on Exception {
        continue;
      }
      if (className != null && !content.contains(className)) continue;
      final unit = await session.getResolvedUnit(path);
      if (unit is ResolvedUnitResult) units.add(unit);
    }
    return units;
  }
}

/// The labels of the named arguments [_Labels.label] of the calls of
/// [_Labels.constructor].
final class _Labels extends RecursiveAstVisitor<void> {
  final ConstructorElement constructor;
  final String label;
  final List<Token> found = <Token>[];

  _Labels({required this.constructor, required this.label});

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (node.constructorName.element?.baseElement == constructor.baseElement) _addFrom(node.argumentList);
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitRedirectingConstructorInvocation(RedirectingConstructorInvocation node) {
    if (node.element?.baseElement == constructor.baseElement) _addFrom(node.argumentList);
    super.visitRedirectingConstructorInvocation(node);
  }

  @override
  void visitSuperConstructorInvocation(SuperConstructorInvocation node) {
    if (node.element?.baseElement == constructor.baseElement) _addFrom(node.argumentList);
    super.visitSuperConstructorInvocation(node);
  }

  void _addFrom(ArgumentList arguments) {
    for (final argument in arguments.arguments) {
      if (argument is NamedArgument && argument.name.lexeme == label) found.add(argument.name);
    }
  }
}

/// The uses of a field in a file: its reads, its writes and the
/// `this._x` parameters that set it.
final class _Uses extends RecursiveAstVisitor<void> {
  final FieldElement field;
  final List<Token> found = <Token>[];
  final List<FieldFormalParameter> named = <FieldFormalParameter>[];

  _Uses(this.field);

  @override
  void visitFieldFormalParameter(FieldFormalParameter node) {
    final element = node.declaredFragment?.element;
    if (element is FieldFormalParameterElement && element.field == field) {
      found.add(node.name);
      if (node.isNamed) named.add(node);
    }
    super.visitFieldFormalParameter(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (!node.inDeclarationContext() && _isField(node.element)) found.add(node.token);
  }

  bool _isField(Element? element) =>
      element == field || (element is PropertyAccessorElement && element.variable == field);
}
