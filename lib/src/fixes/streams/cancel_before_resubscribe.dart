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
import 'package:fiber_services_lints/src/analysis/services/resubscription.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_listen.dart';

/// The quick fix of `service_stream_resubscribe`: writes
/// `_userSub?.cancel();` and `_userSub = null;` right above the nested
/// subscription, the ones that are missing, and turns an arrow handler into
/// a block to hold them.
final class CancelBeforeResubscribe extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.cancelBeforeResubscribe',
    DartFixKindPriority.standard,
    'Cancel the previous subscription first',
  );

  /// The fix for the diagnostic of [context].
  CancelBeforeResubscribe({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final invocation = node.thisOrAncestorOfType<MethodInvocation>();
    final unit = unitResult.unit;
    final services = <ServiceDeclaration>[...ServiceDeclaration.inUnit(unit)];
    Resubscription? resubscription;
    for (final service in services) {
      for (final listen in ServiceListen.of(service: service, unit: unit)) {
        if (listen.node == invocation) {
          resubscription = Resubscription.of(listen);
        }
      }
    }
    if (resubscription == null || resubscription.isComplete) return;
    final field = resubscription.field;
    final content = unitResult.content;
    final statement = resubscription.statement;
    if (statement != null) {
      final indent = _indentOf(statement.offset);
      final lines = <String>[
        if (resubscription.cancel == null && resubscription.reset == null) '$field?.cancel();',
        if (resubscription.reset == null) '$field = null;',
      ];
      final cancelOnly = resubscription.reset != null && resubscription.cancel == null;
      await builder.addDartFileEdit(file, (builder) {
        if (cancelOnly) {
          final reset = resubscription!.reset!;
          builder.addSimpleInsertion(reset.offset, '$field?.cancel();\n$indent');
          return;
        }
        builder.addSimpleInsertion(statement.offset, '${lines.join('\n$indent')}\n$indent');
      });
      return;
    }
    final body = resubscription.listen.node.thisOrAncestorOfType<ExpressionFunctionBody>();
    final assignment = body?.expression;
    if (body == null || assignment is! AssignmentExpression || assignment.rightHandSide != resubscription.listen.node) {
      return;
    }
    final indent = _indentOf(body.offset);
    final inner = '$indent  ';
    final expression = content.substring(body.expression.offset, body.expression.end);
    await builder.addDartFileEdit(file, (builder) {
      builder.addSimpleReplacement(
        SourceRange(body.offset, body.end - body.offset),
        '{\n$inner$field?.cancel();\n$inner$field = null;\n$inner$expression;\n$indent}',
      );
    });
  }

  String _indentOf(int offset) {
    final content = unitResult.content;
    final start = content.lastIndexOf('\n', offset - 1) + 1;
    final line = content.substring(start);
    return RegExp(r'^\s*').stringMatch(line) ?? '';
  }
}
