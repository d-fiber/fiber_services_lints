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
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_services_lints/src/rules/shape/barrel_exports_contracts.dart';

/// The quick fix of `barrel_exports_contracts`: shows only the contracts of
/// the file of a service, or removes the export of an internal service, of
/// a file of `lib/src/` with no service, or of generated code.
///
/// ```dart
/// export 'package:services/src/tasks/task_service.dart';
/// // becomes
/// export 'package:services/src/tasks/task_service.dart' show TaskService;
/// ```
///
/// An export of a model that is a table or a preference is left to you.
final class ExportOnlyContracts extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.exportOnlyContracts',
    DartFixKindPriority.standard,
    'Export only the contracts the app reads',
  );

  /// The fix for the diagnostic of [context].
  ExportOnlyContracts({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.acrossFiles;

  @override
  FixKind get fixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final issue = BarrelExportsContracts.inUnit(unitResult.unit)
        .where((entry) => entry.directive.uri.offset == selectionOffset)
        .firstOrNull;
    final contracts = issue?.contracts;
    if (issue == null || contracts == null) return;
    final directive = issue.directive;
    await builder.addDartFileEdit(file, (builder) {
      if (contracts.isEmpty) {
        final content = unitResult.content;
        final end = directive.end < content.length && content[directive.end] == '\n'
            ? directive.end + 1
            : directive.end;
        builder.addDeletion(SourceRange(directive.offset, end - directive.offset));
        return;
      }
      final show = ' show ${contracts.join(', ')}';
      final combinators = directive.combinators;
      if (combinators.isEmpty) {
        builder.addSimpleInsertion(directive.uri.end, show);
      } else {
        final start = directive.uri.end;
        builder.addSimpleReplacement(SourceRange(start, combinators.last.end - start), show);
      }
    });
  }
}
