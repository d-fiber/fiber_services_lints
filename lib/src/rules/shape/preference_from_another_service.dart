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
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';
import 'package:fiber_services_lints/src/analysis/services/service_types.dart';

/// A warning on a preference of the package read or written from another
/// file than the one that declares it.
///
/// A preference belongs to the service of its file. Another service that
/// needs it goes through the contract of that service, which keeps the
/// checks, the logs and the read-only view in one place.
///
/// Bad:
///
/// ```dart
/// // lib/src/cloud/sync_service.dart
/// if (showDone.value) { ... } // declared in task_service.dart
/// ```
///
/// Good:
///
/// ```dart
/// if (_tasks.showDone.value) { ... } // through TaskService
/// ```
final class PreferenceFromAnotherService extends AnalysisRule {
  /// The diagnostic: `{0}` is the preference, `{1}` the file that declares it.
  static const LintCode code = LintCode(
    'preference_from_another_service',
    "'{0}' is a preference of '{1}': a service reads and writes only the preferences of its own file.",
    correctionMessage:
        "Read it through the contract of the service of '{1}', or move the preference to this file if only this "
        'service uses it.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  PreferenceFromAnotherService()
    : super(
        name: 'preference_from_another_service',
        description: 'A service reads and writes only the preferences declared in its own file.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the reads that break [PreferenceFromAnotherService].
final class _Visitor extends RecursiveAstVisitor<void> {
  final PreferenceFromAnotherService rule;
  ServiceSource? _source;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final source = ServiceSource.of(node);
    if (source == null) return;
    _source = source;
    super.visitCompilationUnit(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final source = _source;
    final element = node.element;
    final variable = element is PropertyAccessorElement ? element.variable : element;
    if (source == null || variable is! PropertyInducingElement || !ServiceTypes.isPreference(variable.type)) return;
    final declared = variable.library.uri;
    if (declared == source.uri || !source.isOwnHandWritten(variable)) return;
    rule.reportAtNode(node, arguments: <Object>[node.name, declared.pathSegments.last]);
  }
}
