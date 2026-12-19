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
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_services_lints/src/analysis/layout/member_source.dart';
import 'package:fiber_services_lints/src/analysis/services/field_uses.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/rules/streams/service_stream_subscription_field.dart';

/// The quick fix of `service_stream_subscription_field` on a field that
/// keeps a subscription that runs once: removes the field and its
/// assignment.
///
/// ```dart
/// void listenToNetwork() => daemon.network.stream.listen(onNetwork);
///
/// // becomes
///
/// void listenToNetwork() => daemon.network.stream.listen(onNetwork);
/// ```
///
/// A field read anywhere else, such as in a cancel, or declared with
/// another field, is left alone.
final class DropSubscriptionField extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.dropSubscriptionField',
    DartFixKindPriority.standard,
    'Remove the field of a subscription that runs once',
  );

  /// The fix for the diagnostic of [context].
  DropSubscriptionField({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final variable = node.thisOrAncestorOfType<VariableDeclaration>();
    final declaration = node.thisOrAncestorOfType<ClassDeclaration>();
    final fieldDeclaration = node.thisOrAncestorOfType<FieldDeclaration>();
    final service = declaration == null ? null : ServiceDeclaration.of(declaration);
    final element = variable?.declaredFragment?.element;
    if (service == null || element == null || fieldDeclaration == null) return;
    if (fieldDeclaration.fields.variables.length != 1) return;
    final unit = unitResult.unit;
    if (!ServiceStreamSubscriptionField.fieldsOfOnce(service: service, unit: unit).containsKey(element)) return;
    final assignments = <AssignmentExpression>[];
    for (final use in FieldUses.of(unit: unit, field: element)) {
      final parent = use.parent;
      if (use == variable?.name) continue;
      if (parent is! AssignmentExpression || parent.leftHandSide != use) return;
      assignments.add(parent);
    }
    final content = unitResult.content;
    final source = MemberSource(content);
    final start = source.startOf(fieldDeclaration);
    final newline = content.indexOf('\n', fieldDeclaration.end);
    final end = newline < 0 ? fieldDeclaration.end : newline + 1;
    final next = content.indexOf(RegExp(r'\S'), end);
    final isLast = next >= 0 && content.startsWith('}', next);
    final isAfterBlank = start >= 2 && content.substring(start - 2, start) == '\n\n';
    await builder.addDartFileEdit(file, (builder) {
      for (final assignment in assignments) {
        final value = assignment.rightHandSide;
        builder.addDeletion(SourceRange(assignment.offset, value.offset - assignment.offset));
      }
      final removed = isAfterBlank && isLast ? start - 1 : start;
      builder.addDeletion(SourceRange(removed, end - removed));
      final import = _asyncImportLeftUnused(unit: unit, removed: fieldDeclaration);
      if (import != null) {
        final after = content.indexOf(RegExp(r'\S'), import.end);
        builder.addDeletion(SourceRange(import.offset, (after < 0 ? import.end : after) - import.offset));
      }
    });
  }

  /// The import of `dart:async` when [removed] names the only type of it
  /// that [unit] reads, or null.
  static ImportDirective? _asyncImportLeftUnused({required CompilationUnit unit, required AstNode removed}) {
    final import = unit.directives
        .whereType<ImportDirective>()
        .where((directive) => directive.uri.stringValue == 'dart:async' && directive.prefix == null)
        .firstOrNull;
    if (import == null) return null;
    final finder = _AsyncNames(removed);
    unit.accept(finder);
    return finder.isFound ? null : import;
  }
}

/// Finds a name of `dart:async` outside the removed declaration.
final class _AsyncNames extends RecursiveAstVisitor<void> {
  final AstNode removed;
  bool isFound = false;

  _AsyncNames(this.removed);

  @override
  void visitNamedType(NamedType node) {
    if (_isAsync(node.element) && !_isInRemoved(node)) isFound = true;
    super.visitNamedType(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (_isAsync(node.element) && !_isInRemoved(node)) isFound = true;
  }

  bool _isInRemoved(AstNode node) => node.offset >= removed.offset && node.end <= removed.end;

  /// Whether [element] is a declaration of `dart:async` named on its own,
  /// a class such as `Timer` or a function such as `unawaited`, which only
  /// the import gives; a member such as `listen` comes with its type, and
  /// `Future` and `Stream` with `dart:core`.
  static bool _isAsync(Element? element) =>
      element?.enclosingElement is LibraryElement &&
      (element?.library?.isDartAsync ?? false) &&
      !_fromCore.contains(element?.name);

  /// The declarations of `dart:async` that `dart:core` exports too.
  static const List<String> _fromCore = <String>['Future', 'Stream'];
}
