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
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/file_system/file_system.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_services_lints/src/analysis/layout/member_source.dart';
import 'package:fiber_services_lints/src/rules/lifecycle/service_constructor.dart';

/// The quick fix of `service_constructor`: deletes a constructor that does
/// nothing, with its comment and the blank line before it.
///
/// The constructor the class then has is not `const`: a `const` call of a
/// deleted `const` constructor, in any file of the package, such as a test,
/// loses its `const`. A call that is constant without the keyword, inside
/// a `const` list or variable, leaves the constructor alone.
final class DeleteServiceConstructor extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.deleteServiceConstructor',
    DartFixKindPriority.standard,
    'Delete the constructor',
  );

  /// The fix for the diagnostic of [context].
  DeleteServiceConstructor({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.automatically;

  @override
  FixKind get fixKind => kind;

  @override
  FixKind get multiFixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final constructor = node.thisOrAncestorOfType<ConstructorDeclaration>();
    final body = constructor?.parent;
    if (constructor == null || body is! BlockClassBody || !ServiceConstructor.doesNothing(constructor)) return;
    final members = body.members;
    final index = members.indexOf(constructor);
    final source = MemberSource(unitResult.content);
    final SourceRange range;
    if (index > 0) {
      final previous = members[index - 1].end;
      range = SourceRange(previous, constructor.end - previous);
    } else if (members.length > 1) {
      final start = source.startOf(constructor);
      range = SourceRange(start, source.startOf(members[1]) - start);
    } else {
      final start = body.leftBracket.end;
      range = SourceRange(start, body.rightBracket.offset - start);
    }
    final element = constructor.declaredFragment?.element;
    final calls = <String, List<int>>{};
    if (constructor.constKeyword != null && element != null) {
      for (final unit in await _units(constructor.typeName?.name ?? '')) {
        final finder = _ConstCalls(element);
        unit.unit.accept(finder);
        if (finder.isImplicit) return;
        if (finder.keywords.isNotEmpty) calls[unit.path] = finder.keywords;
      }
    }
    await builder.addDartFileEdit(file, (builder) {
      builder.addDeletion(range);
      for (final offset in calls[file] ?? const <int>[]) {
        builder.addDeletion(SourceRange(offset, 'const '.length));
      }
    });
    for (final entry in calls.entries) {
      if (entry.key == file) continue;
      await builder.addDartFileEdit(entry.key, (builder) {
        for (final offset in entry.value) {
          builder.addDeletion(SourceRange(offset, 'const '.length));
        }
      });
    }
  }

  /// The resolved files of the package that name [name], this one first.
  Future<List<ResolvedUnitResult>> _units(String name) async {
    final units = <ResolvedUnitResult>[unitResult];
    final session = unitResult.session;
    for (final path in session.analysisContext.contextRoot.analyzedFiles()) {
      if (!path.endsWith('.dart') || path == unitResult.path) continue;
      final String content;
      try {
        content = session.resourceProvider.getFile(path).readAsStringSync();
      } on FileSystemException {
        continue;
      }
      if (!content.contains(name)) continue;
      final unit = await session.getResolvedUnit(path);
      if (unit is ResolvedUnitResult) units.add(unit);
    }
    return units;
  }
}

/// Finds the `const` calls of a constructor: where the keyword `const ` is
/// written, and whether one call is constant without it.
final class _ConstCalls extends RecursiveAstVisitor<void> {
  final ConstructorElement constructor;
  final List<int> keywords = <int>[];
  bool isImplicit = false;

  _ConstCalls(this.constructor);

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (node.constructorName.element?.baseElement == constructor) {
      final keyword = node.keyword;
      if (keyword != null && keyword.lexeme == 'const') {
        keywords.add(keyword.offset);
      } else if (node.isConst) {
        isImplicit = true;
      }
    }
    super.visitInstanceCreationExpression(node);
  }
}
