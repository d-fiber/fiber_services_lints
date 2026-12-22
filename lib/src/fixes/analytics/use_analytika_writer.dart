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
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';

/// The quick fix of `typed_analytics_only` for what a service writes
/// through the facade and its `analytika` writes too:
/// `Analytika.interactions.errorShown(id)` becomes `analytika.errorShown(id)`,
/// and so do `retried` and `searched`.
///
/// It is offered only where `analytika` is a member, in a service or in its
/// extension.
final class UseAnalytikaWriter extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind('fiber.fix.useAnalytikaWriter', DartFixKindPriority.standard, "Go through 'analytika'");

  /// The methods of the interactions `analytika` writes too.
  static const List<String> methods = <String>['errorShown', 'retried', 'searched'];

  /// The fix for the diagnostic of [context].
  UseAnalytikaWriter({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.automatically;

  @override
  FixKind get fixKind => kind;

  @override
  FixKind get multiFixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final facade = node;
    if (facade is! PrefixedIdentifier || facade.identifier.name != 'interactions') return;
    final call = facade.parent;
    if (call is! MethodInvocation || call.target != facade || !methods.contains(call.methodName.name)) return;
    if (!_hasAnalytika(facade)) return;
    await builder.addDartFileEdit(
      file,
      (builder) => builder.addSimpleReplacement(SourceRange(facade.offset, facade.length), 'analytika'),
    );
  }

  /// Whether the class or the extension around [node] has an `analytika`.
  static bool _hasAnalytika(AstNode node) {
    for (AstNode? current = node; current != null; current = current.parent) {
      final InterfaceElement? element = switch (current) {
        ClassDeclaration() => current.declaredFragment?.element,
        ExtensionDeclaration(:final onClause?) => switch (onClause.extendedType.type?.element) {
          final InterfaceElement extended => extended,
          _ => null,
        },
        _ => null,
      };
      if (element != null) return element.lookUpGetter(name: 'analytika', library: element.library) != null;
    }
    return false;
  }
}
