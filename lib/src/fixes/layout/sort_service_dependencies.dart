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
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_dart.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_services_lints/src/analysis/layout/member_source.dart';
import 'package:fiber_services_lints/src/analysis/services/dependency_order.dart';
import 'package:fiber_services_lints/src/analysis/services/implementation_members.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';

/// The quick fix of `service_dependency_order`: sorts the fields the
/// constructor sets by the name of their type, with their comments, and
/// the parameters of each constructor that set them.
final class SortServiceDependencies extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.sortServiceDependencies',
    DartFixKindPriority.standard,
    'Sort the dependencies of the service',
  );

  /// The fix for the diagnostic of [context].
  SortServiceDependencies({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final declaration = node.thisOrAncestorOfType<ClassDeclaration>();
    final service = declaration == null ? null : ServiceDeclaration.of(declaration);
    final members = service == null ? null : ImplementationMembers.of(service: service, unit: unitResult.unit);
    if (members == null || DependencyOrder.misplacedIn(members).isEmpty) return;
    final source = MemberSource(unitResult.content);
    await builder.addDartFileEdit(file, (builder) {
      _sort(
        builder: builder,
        written: DependencyOrder.fieldsOf(members),
        startOf: (node) => source.startOf(node as ClassMember),
      );
      for (final group in DependencyOrder.parametersOf(members)) {
        _sort(builder: builder, written: group, startOf: (node) => node.offset);
      }
    });
  }

  /// Writes in the place of each of [written] the one that comes there once
  /// they are sorted, from [startOf] to its end.
  void _sort({
    required DartFileEditBuilder builder,
    required List<Dependency> written,
    required int Function(AstNode) startOf,
  }) {
    final sorted = DependencyOrder.sorted(written);
    for (var index = 0; index < written.length; index++) {
      final slot = written[index].node;
      final moved = sorted[index].node;
      if (slot == moved) continue;
      final start = startOf(slot);
      builder.addSimpleReplacement(
        SourceRange(start, slot.end - start),
        unitResult.content.substring(startOf(moved), moved.end),
      );
    }
  }
}
