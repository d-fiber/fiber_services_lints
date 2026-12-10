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
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';

/// The quick fix of `service_helpers_in_extension`: moves the helper into
/// the unnamed extension right below the service, creating it when there
/// is none, drops the `_` of its name and its `static`, and renames its
/// uses in the file.
///
/// The `_` stays when the file already uses the bare name. The fix writes
/// nothing when a use of the helper has no instance to call it on, such as
/// in a static member or an initializer, or when the helper reads a static
/// member of the class by its bare name, which the extension cannot see.
final class MoveToServiceExtension extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.moveToServiceExtension',
    DartFixKindPriority.standard,
    'Move it to the extension of the service',
  );

  /// The fix for the diagnostic of [context].
  MoveToServiceExtension({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final helper = node.thisOrAncestorOfType<MethodDeclaration>();
    final declaration = helper?.thisOrAncestorOfType<ClassDeclaration>();
    final service = declaration == null ? null : ServiceDeclaration.of(declaration);
    final target = helper?.declaredFragment?.element;
    final body = declaration?.body;
    if (helper == null || service == null || target == null || body is! BlockClassBody) return;
    final unit = unitResult.unit;
    final uses = _Uses.of(unit: unit, target: target, service: service.element);
    if (uses == null || _readsStaticByBareName(helper: helper, service: service.element)) return;
    final name = _nameFor(helper: helper, service: service.element);
    final source = MemberSource(unitResult.content);
    final start = source.startOf(helper);
    final inside = <_Rename>[
      for (final use in uses.renames)
        if (use.offset >= start && use.end <= helper.end) use,
    ];
    final outside = <_Rename>[
      for (final use in uses.renames)
        if (use.offset < start || use.end > helper.end) use,
    ];
    final moved = _movedText(helper: helper, start: start, name: name, renames: inside, source: source);
    final extension = _extensionBelow(unit: unit, declaration: declaration!, service: service.element);
    await builder.addDartFileEdit(file, (builder) {
      builder.addDeletion(_removal(helper: helper, members: body.members, body: body, source: source));
      for (final use in outside) {
        builder.addSimpleReplacement(SourceRange(use.offset, use.end - use.offset), name);
      }
      final extensionBody = extension?.body;
      if (extensionBody is BlockClassBody && extensionBody.members.isNotEmpty) {
        builder.addSimpleInsertion(source.lineStartOf(extensionBody.rightBracket.offset), '\n$moved\n');
      } else if (extensionBody is BlockClassBody) {
        final bracket = extensionBody.leftBracket;
        builder.addSimpleReplacement(
          SourceRange(bracket.offset, extensionBody.rightBracket.end - bracket.offset),
          '{\n$moved\n}',
        );
      } else {
        builder.addSimpleInsertion(declaration.end, '\n\nextension on ${service.name.lexeme} {\n$moved\n}');
      }
    });
  }

  /// The name of the helper in the extension: without its `_`, unless the
  /// file or a supertype of the service already uses that name.
  String _nameFor({required MethodDeclaration helper, required ClassElement service}) {
    final name = helper.name.lexeme;
    if (!name.startsWith('_')) return name;
    final bare = name.replaceFirst(RegExp('^_+'), '');
    final isUsed =
        bare.isEmpty ||
        RegExp('\\b$bare\\b').hasMatch(unitResult.content) ||
        service.allSupertypes.any(
          (type) => type.getMethod(bare) != null || type.getGetter(bare) != null || type.getSetter(bare) != null,
        );
    return isUsed ? name : bare;
  }

  /// The text of [helper] as the extension declares it: its name renamed,
  /// its uses inside it renamed, and without `static`.
  static String _movedText({
    required MethodDeclaration helper,
    required int start,
    required String name,
    required List<_Rename> renames,
    required MemberSource source,
  }) {
    final edits = <_Rename>[...renames, _Rename(offset: helper.name.offset, end: helper.name.end)];
    final modifier = helper.modifierKeyword;
    var text = source.content.substring(start, helper.end);
    final sorted = edits..sort((a, b) => b.offset.compareTo(a.offset));
    for (final edit in sorted) {
      text = text.replaceRange(edit.offset - start, edit.end - start, name);
    }
    if (modifier != null && modifier.lexeme == 'static') {
      final at = modifier.offset - start;
      text = text.replaceRange(at, at + modifier.length + 1, '');
    }
    return text;
  }

  /// The text to delete: [helper] with the blank line above it.
  static SourceRange _removal({
    required MethodDeclaration helper,
    required List<ClassMember> members,
    required BlockClassBody body,
    required MemberSource source,
  }) {
    final index = members.indexOf(helper);
    if (index > 0) {
      final previous = members[index - 1].end;
      return SourceRange(previous, helper.end - previous);
    }
    if (members.length > 1) {
      final start = source.startOf(helper);
      return SourceRange(start, source.startOf(members[1]) - start);
    }
    final start = body.leftBracket.end;
    return SourceRange(start, body.rightBracket.offset - start);
  }

  /// The unnamed extension on [service] declared right below [declaration].
  static ExtensionDeclaration? _extensionBelow({
    required CompilationUnit unit,
    required ClassDeclaration declaration,
    required ClassElement service,
  }) {
    final index = unit.declarations.indexOf(declaration);
    final next = index + 1 < unit.declarations.length ? unit.declarations[index + 1] : null;
    if (next is! ExtensionDeclaration || next.name != null) return null;
    return next.onClause?.extendedType.type?.element == service ? next : null;
  }

  static bool _readsStaticByBareName({required MethodDeclaration helper, required ClassElement service}) {
    final finder = _StaticByBareName(service: service, helper: helper.declaredFragment?.element);
    helper.body.accept(finder);
    return finder.isFound;
  }
}

/// A use of the helper to rename: the text from [offset] to [end].
final class _Rename {
  final int offset;
  final int end;

  const _Rename({required this.offset, required this.end});
}

/// The uses of a helper in a file, or null when one of them has no
/// instance of the service to call the helper on.
final class _Uses extends RecursiveAstVisitor<void> {
  final Element target;
  final ClassElement service;
  final List<_Rename> renames = <_Rename>[];
  bool isBlocked = false;

  _Uses._({required this.target, required this.service});

  static _Uses? of({required CompilationUnit unit, required Element target, required ClassElement service}) {
    final uses = _Uses._(target: target, service: service);
    unit.accept(uses);
    return uses.isBlocked ? null : uses;
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final parent = node.parent;
    final isWritten = parent is AssignmentExpression && parent.leftHandSide == node && parent.writeElement == target;
    if (node.element != target && !isWritten) return;
    if (!_hasInstance(node)) {
      isBlocked = true;
      return;
    }
    if (parent is PrefixedIdentifier && parent.identifier == node && parent.prefix.element == service) {
      renames.add(_Rename(offset: parent.offset, end: parent.end));
      return;
    }
    if (parent is MethodInvocation && parent.methodName == node) {
      final receiver = parent.target;
      if (receiver is Identifier && receiver.element == service) {
        renames.add(_Rename(offset: receiver.offset, end: node.end));
        return;
      }
    }
    renames.add(_Rename(offset: node.offset, end: node.end));
  }

  bool _hasInstance(AstNode node) {
    for (AstNode? current = node; current != null; current = current.parent) {
      final parent = current.parent;
      if (parent is ConstructorDeclaration) return current == parent.body;
      if (current is MethodDeclaration) {
        if (current.declaredFragment?.element == target) return true;
        final owner = current.parent?.parent;
        final ownerElement = switch (owner) {
          ClassDeclaration() => owner.declaredFragment?.element,
          ExtensionDeclaration() => owner.onClause?.extendedType.type?.element,
          _ => null,
        };
        return !current.isStatic && ownerElement == service;
      }
      if (current is FieldDeclaration || current is CompilationUnitMember) return false;
    }
    return false;
  }
}

/// Finds a static member of the service read by its bare name.
final class _StaticByBareName extends RecursiveAstVisitor<void> {
  final ClassElement service;
  final Element? helper;
  bool isFound = false;

  _StaticByBareName({required this.service, required this.helper});

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final element = node.element;
    final parent = node.parent;
    final isQualified =
        (parent is PrefixedIdentifier && parent.identifier == node) ||
        (parent is PropertyAccess && parent.propertyName == node) ||
        (parent is MethodInvocation && parent.methodName == node && parent.target != null);
    if (isQualified || element == null || element == helper || element.enclosingElement != service) return;
    final isStatic = switch (element) {
      ExecutableElement(:final isStatic) => isStatic,
      FieldElement(:final isStatic) => isStatic,
      _ => false,
    };
    if (isStatic) {
      isFound = true;
    }
  }
}
