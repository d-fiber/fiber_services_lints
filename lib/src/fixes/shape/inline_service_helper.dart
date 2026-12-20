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
import 'package:fiber_services_lints/src/analysis/services/inline_helper.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';

/// The quick fix of `service_helper_inline`: writes the call of the helper
/// where it is called, its parameters replaced by their arguments, then
/// deletes the helper, with its comment, and the extension when the helper
/// was its only member.
final class InlineServiceHelper extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind('fiber.fix.inlineServiceHelper', DartFixKindPriority.standard, 'Call it directly');

  /// The fix for the diagnostic of [context].
  InlineServiceHelper({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.automatically;

  @override
  FixKind get fixKind => kind;

  @override
  FixKind get multiFixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final method = node.thisOrAncestorOfType<MethodDeclaration>();
    final unit = node.thisOrAncestorOfType<CompilationUnit>();
    if (method == null || unit == null) return;
    InlineHelper? inline;
    for (final service in ServiceDeclaration.inUnit(unit)) {
      for (final candidate in InlineHelper.of(service: service, unit: unit)) {
        if (candidate.helper == method) inline = candidate;
      }
    }
    if (inline == null) return;
    final call = inline.call;
    final replacement = inline.replacement;
    final extension = method.thisOrAncestorOfType<ExtensionDeclaration>();
    final removed = extension != null && extension.body.members.length == 1 ? extension : method;
    final first = removed.metadata.isEmpty
        ? removed.firstTokenAfterCommentAndMetadata
        : removed.metadata.first.beginToken;
    final previous = first.previous;
    final start = previous == null || previous.isEof ? 0 : previous.end;
    await builder.addDartFileEdit(file, (builder) {
      builder
        ..addSimpleReplacement(SourceRange(call.offset, call.length), replacement)
        ..addDeletion(SourceRange(start, removed.end - start));
    });
  }
}
