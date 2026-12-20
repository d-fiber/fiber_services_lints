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

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_services_lints/src/analysis/services/inline_helper.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a helper of the extension of a service that only passes
/// its parameters to one call, and that the file calls once: the call is
/// written where it is needed, and the helper goes.
///
/// A helper is reported when all of these hold:
///
/// * the file calls it once, as a statement;
/// * its body is one call of a field of the service, or of `log`,
///   `analytika`, `jobs`, `events` or `daemon`, reached through getters
///   only: `_drafts.removeAt(index)`, `log.draft.discarded(id: id)`,
///   `jobs.backup.uploadBackup.add(task)`, `_clock.reset()`;
/// * each argument of that call is a parameter of the helper, a getter of
///   one, such as `draft.id`, a literal or an enum value, and so is each
///   argument of the helper where it is called: no closure, condition,
///   operator, `await` of another call or object built in place.
///
/// `service_overrides_call_extension` accepts such a call in an override.
///
/// Bad:
///
/// ```dart
/// @override
/// void discard(DraftId id) {
///   final index = indexOf(id);
///   if (index == -1) return;
///   removeAt(index);
///   logDiscarded(id);
/// }
///
/// extension on DraftServiceImpl {
///   int indexOf(DraftId id) => _drafts.value.indexWhere((draft) => draft.id == id);
///
///   void removeAt(int index) => _drafts.removeAt(index);
///
///   void logDiscarded(DraftId id) => log.draft.discarded(id: id);
/// }
/// ```
///
/// Good:
///
/// ```dart
/// @override
/// void discard(DraftId id) {
///   final index = indexOf(id);
///   if (index == -1) return;
///   _drafts.removeAt(index);
///   log.draft.discarded(id: id);
/// }
///
/// extension on DraftServiceImpl {
///   int indexOf(DraftId id) => _drafts.value.indexWhere((draft) => draft.id == id);
/// }
/// ```
///
/// `indexOf` stays: its call holds a closure. A helper of several
/// statements, or called twice, stays too. The quick fix writes the call in
/// place of the helper, its parameters replaced by their arguments, and
/// deletes the helper.
final class ServiceHelperInline extends AnalysisRule {
  /// The diagnostic: `{0}` is the helper.
  static const LintCode code = LintCode(
    'service_helper_inline',
    "'{0}' only passes its parameters to one call, and is called once: call it directly.",
    correctionMessage: "Write the call of '{0}' where it is called, and delete '{0}'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceHelperInline()
    : super(
        name: 'service_helper_inline',
        description: 'A helper that only makes one call, called once, is written where it is called.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the helpers that break [ServiceHelperInline].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceHelperInline rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final service in ServiceDeclaration.inUnit(node)) {
      for (final inline in InlineHelper.of(service: service, unit: node)) {
        rule.reportAtToken(inline.helper.name, arguments: <Object>[inline.helper.name.lexeme]);
      }
    }
  }
}
