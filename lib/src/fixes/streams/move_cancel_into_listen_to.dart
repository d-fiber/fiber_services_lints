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
import 'package:fiber_services_lints/src/analysis/services/listen_to_method.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';

/// The quick fix of `service_stream_resubscribe` on a `listenTo` method:
/// writes `_xSub?.cancel();` and `_xSub = null;`, then a blank line, at the
/// top of a `listenTo` that can run again, moving them from its caller when
/// the caller has them, and removes them from a `listenTo` that runs once,
/// which becomes an arrow again.
///
/// The body of the `listenTo` is always written again whole, so that two
/// fixes on the same method in one pass never both apply.
final class MoveCancelIntoListenTo extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.moveCancelIntoListenTo',
    DartFixKindPriority.standard,
    "Cancel the previous subscription in the 'listenTo' method",
  );

  /// The fix for the diagnostic of [context].
  MoveCancelIntoListenTo({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final unit = unitResult.unit;
    final content = unitResult.content;
    for (final service in ServiceDeclaration.inUnit(unit)) {
      for (final listenTo in ListenToMethod.of(service: service, unit: unit)) {
        final indent = _indentOf(listenTo.method.offset);
        if (listenTo.isStartOnly) {
          if (node != listenTo.cancel) continue;
          await builder.addDartFileEdit(
            file,
            (builder) => builder.addSimpleReplacement(listenTo.bodyRange, listenTo.arrowBody(content)),
          );
          return;
        }
        final isMissing = node == listenTo.listener.listen.node.methodName;
        final callers = <List<Statement>>[for (final call in listenTo.calls) listenTo.cancelsAround(call)]
            .where((cancels) => cancels.isNotEmpty)
            .toList();
        final isInCaller = callers.any((cancels) => cancels.first == node);
        if (!isMissing && !isInCaller) continue;
        await builder.addDartFileEdit(file, (builder) {
          if (!listenTo.hasCancel) {
            builder.addSimpleReplacement(listenTo.bodyRange, listenTo.bodyWithCancel(content: content, indent: indent));
          }
          for (final cancels in callers) {
            for (final statement in cancels) {
              builder.addDeletion(_lineOf(statement));
            }
          }
        });
        return;
      }
    }
  }

  /// The range of the line of [statement], with its line break.
  SourceRange _lineOf(Statement statement) {
    final content = unitResult.content;
    final start = content.lastIndexOf('\n', statement.offset - 1) + 1;
    final next = content.indexOf('\n', statement.end);
    final end = next < 0 ? content.length : next + 1;
    return SourceRange(start, end - start);
  }

  String _indentOf(int offset) {
    final content = unitResult.content;
    final start = content.lastIndexOf('\n', offset - 1) + 1;
    return RegExp(r'^[ \t]*').stringMatch(content.substring(start)) ?? '';
  }
}
