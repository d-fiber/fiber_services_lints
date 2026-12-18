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
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_services_lints/src/rules/flow/service_async_needs_await.dart';

/// The quick fix of `service_async_needs_await`: removes `async` from a
/// method that returns a `Future` it is given, so that it returns that
/// `Future` itself.
///
/// ```dart
/// Future<bool> clearToken() async => _token.set(null);
/// // becomes
/// Future<bool> clearToken() => _token.set(null);
/// ```
///
/// A method whose body does something else, or returns a value that is not
/// a `Future`, is left as it is: making it synchronous changes what it
/// returns, which its callers decide.
final class RemoveAsync extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind('fiber.fix.removeAsync', DartFixKindPriority.standard, "Remove 'async'");

  /// The fix for the diagnostic of [context].
  RemoveAsync({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.acrossFiles;

  @override
  FixKind get fixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final method = ServiceAsyncNeedsAwait.inUnit(unitResult.unit)
        .where((entry) => entry.name.offset == (diagnosticOffset ?? selectionOffset))
        .firstOrNull;
    final body = method?.body;
    final keyword = body?.keyword;
    if (body == null || keyword == null) return;
    final returned = switch (body) {
      ExpressionFunctionBody(:final expression) => expression,
      BlockFunctionBody(block: Block(:final statements))
          when statements.length == 1 && statements.single is ReturnStatement =>
        (statements.single as ReturnStatement).expression,
      _ => null,
    };
    final type = returned?.staticType;
    if (type is! InterfaceType || !type.isDartAsyncFuture) return;
    final content = unitResult.content;
    var start = keyword.offset;
    while (start > 0 && content[start - 1] == ' ') {
      start--;
    }
    await builder.addDartFileEdit(file, (builder) {
      builder.addDeletion(SourceRange(start, keyword.end - start));
    });
  }
}
