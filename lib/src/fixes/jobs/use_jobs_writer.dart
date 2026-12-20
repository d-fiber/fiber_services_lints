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
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_services_lints/src/rules/jobs/service_no_jobs_facade.dart';

/// The quick fix of `service_no_jobs_facade`: writes `jobs.cancel(id)` for
/// `Jobs.cancel(id)`, and `jobs.backup.uploadBackup.add(UploadBackup(name))`
/// for `Jobs.enqueue(task: UploadBackup(name))` of a job of the file.
final class UseJobsWriter extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind('fiber.fix.useJobsWriter', DartFixKindPriority.standard, "Go through 'jobs'");

  /// The fix for the diagnostic of [context].
  UseJobsWriter({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.automatically;

  @override
  FixKind get fixKind => kind;

  @override
  FixKind get multiFixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final use = _reportedUse();
    final uri = unitResult.unit.declaredFragment?.source.uri;
    if (use == null || uri == null) return;
    final rewrite = ServiceNoJobsFacade.rewriteOf(use: use, unit: unitResult.unit, uri: uri);
    if (rewrite == null) return;
    await builder.addDartFileEdit(
      file,
      (builder) => builder.addSimpleReplacement(SourceRange(use.offset, use.length), rewrite),
    );
  }

  /// The use of `Jobs` the diagnostic covers.
  Expression? _reportedUse() {
    for (AstNode? current = node; current != null; current = current.parent) {
      if (current is Expression && current.offset == selectionOffset && current.length == selectionLength) {
        return current;
      }
      if (current.offset < selectionOffset || current.end > selectionOffset + selectionLength) break;
    }
    return null;
  }
}
