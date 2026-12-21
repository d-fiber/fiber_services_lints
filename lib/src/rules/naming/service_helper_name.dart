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
import 'package:fiber_services_lints/src/analysis/services/helper_name.dart';
import 'package:fiber_services_lints/src/analysis/services/inline_helper.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_extension.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a helper of the extension of a service whose body is one
/// instruction that already says what it does, and that is named
/// otherwise.
///
/// Such a helper takes its name from that instruction, so that two
/// services never name the same step two ways:
///
/// | Body | Name |
/// | --- | --- |
/// | `_tasks.close()` | `closeTasks` |
/// | `_syncTimer?.cancel(); _syncTimer = null;` | `cancelSyncTimer` |
/// | `log.sync.synced(...)` | `logSynced` |
/// | `_isDoneShown.set(isShown)` on a preference | `saveIsDoneShown` |
/// | `_volume.value = volume` with its parameter | `setVolume` |
///
/// Bad:
///
/// ```dart
/// extension on SyncServiceImpl {
///   Future<bool> setIsMeteredSyncAllowed(bool isAllowed) => _isMeteredSyncAllowed.set(isAllowed);
/// }
/// ```
///
/// Good:
///
/// ```dart
/// extension on SyncServiceImpl {
///   Future<bool> saveIsMeteredSyncAllowed(bool isAllowed) => _isMeteredSyncAllowed.set(isAllowed);
/// }
/// ```
///
/// A preference is saved, `save...`, and an observable or a field is set,
/// `set...`, whether with `_x.value = x` or `_x.set(x)`, so the contract keeps `set...` for itself. A helper whose name
/// another member already has keeps its own, and any other body, such as
/// `markBusy() => _isBusy.set(true)`, names its helper freely. A helper
/// that `service_helper_inline` reports is not named: it goes. The quick
/// fix renames the helper and its calls in the file.
final class ServiceHelperName extends AnalysisRule {
  /// The diagnostic: `{0}` is the helper, `{1}` what it does, `{2}` its
  /// name.
  static const LintCode code = LintCode(
    'service_helper_name',
    "'{0}' only {1}: a helper with this one instruction is named '{2}'.",
    correctionMessage: "Rename it '{2}'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceHelperName()
    : super(
        name: 'service_helper_name',
        description: 'A helper whose body is one named step takes the name of that step.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(rule: this, context: context));
}

/// Reports the helpers that break [ServiceHelperName].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceHelperName rule;
  final RuleContext context;

  _Visitor({required this.rule, required this.context});

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final content = context.currentUnit?.content;
    if (ServiceSource.of(node) == null || content == null) return;
    for (final service in ServiceDeclaration.inUnit(node)) {
      final extension = ServiceExtension(service: service, unit: node, content: content);
      final inlined = <MethodDeclaration>{
        for (final inline in InlineHelper.of(service: service, unit: node)) inline.helper,
      };
      for (final method in extension.methods) {
        if (inlined.contains(method)) continue;
        final helper = HelperName.of(method);
        if (helper == null || helper.name == method.name.lexeme || !extension.isFree(helper.name)) continue;
        rule.reportAtToken(method.name, arguments: <Object>[method.name.lexeme, helper.does, helper.name]);
      }
    }
  }
}
