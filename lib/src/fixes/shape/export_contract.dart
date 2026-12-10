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
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_services_lints/src/analysis/services/package_barrel.dart';
import 'package:fiber_services_lints/src/rules/shape/contract_exported.dart';

/// The quick fix of `contract_exported`: exports the contract from the
/// library of the package, with `show`.
///
/// ```dart
/// // lib/services.dart gets
/// export 'package:services/src/tasks/task_service.dart' show TaskService;
/// ```
///
/// When the file is already exported with `show`, the contract is added to
/// it; otherwise the export is written among the others, in the order of
/// their URIs.
final class ExportContract extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind('fiber.fix.exportContract', DartFixKindPriority.standard, 'Export the contract');

  /// The fix for the diagnostic of [context].
  ExportContract({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final uri = unitResult.unit.declaredFragment?.source.uri;
    if (uri == null) return;
    final barrel = PackageBarrel.ofFile(files: unitResult.session.resourceProvider, path: file, fileUri: uri);
    if (barrel == null) return;
    final contract = ContractExported.missingIn(
      unit: unitResult.unit,
      barrel: barrel,
    ).where((entry) => entry.name.offset == selectionOffset).firstOrNull;
    if (contract == null) return;
    final name = contract.name.lexeme;
    final existing = barrel.exportOf(uri).where((directive) => directive.combinators.isNotEmpty).firstOrNull;
    await builder.addDartFileEdit(barrel.file.path, (builder) {
      final show = existing?.combinators.whereType<ShowCombinator>().lastOrNull;
      if (show != null) {
        builder.addSimpleInsertion(show.end, ', $name');
        return;
      }
      final line = "export '$uri' show $name;\n";
      final after = barrel.exports
          .where((directive) => (directive.uri.stringValue ?? '').compareTo(uri.toString()) > 0)
          .firstOrNull;
      if (after != null) {
        builder.addSimpleInsertion(after.offset, line);
      } else if (barrel.exports.isNotEmpty) {
        builder.addSimpleInsertion(barrel.exports.last.end, '\n${line.trimRight()}');
      } else {
        builder.addSimpleInsertion(barrel.file.readAsStringSync().length, '\n$line');
      }
    });
  }
}
