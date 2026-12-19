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
import 'package:fiber_services_lints/src/analysis/services/extension_order.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_extension.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a helper of the extension of a service written below one
/// that comes after it: the helpers come in the order the class first
/// calls them, its members read from the top, depth first, so a helper is
/// followed by the helpers it calls, and an `on<X>` comes right below its
/// `listenTo<X>`. The helpers the class never calls come last. The file
/// then reads from the top as the service runs.
///
/// Bad:
///
/// ```dart
/// @Service()
/// final class SyncServiceImpl extends ServiceImpl implements SyncService {
///   @override
///   void init() => listenToNetwork();
/// }
///
/// extension on SyncServiceImpl {
///   void onNetwork(DeviceNetwork network) { ... }
///
///   void listenToNetwork() => daemon.network.stream.listen(onNetwork);
/// }
/// ```
///
/// Good:
///
/// ```dart
/// extension on SyncServiceImpl {
///   void listenToNetwork() => daemon.network.stream.listen(onNetwork);
///
///   void onNetwork(DeviceNetwork network) { ... }
/// }
/// ```
///
/// A helper is called when the class or a helper names it, as a call or a
/// tear-off. The quick fix writes the helpers again in that order, with
/// their comments.
final class ServiceExtensionMemberOrder extends AnalysisRule {
  /// The diagnostic: `{0}` is the helper, `{1}` the helper it goes above,
  /// `{2}` why.
  static const LintCode code = LintCode(
    'service_extension_member_order',
    "'{0}' comes above '{1}', {2}.",
    correctionMessage:
        'Order the extension as the class first calls its helpers, depth first, and put the helpers the class '
        'never calls last.',
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ServiceExtensionMemberOrder()
    : super(
        name: 'service_extension_member_order',
        description:
            'The extension of a service declares its helpers in the order the class first calls them, depth first, '
            'and the helpers the class never calls last.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the helpers that break [ServiceExtensionMemberOrder].
final class _Visitor extends SimpleAstVisitor<void> {
  final ServiceExtensionMemberOrder rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final source = ServiceSource.of(node);
    if (source == null) return;
    for (final service in ServiceDeclaration.inUnit(node)) {
      final order = ExtensionOrder.of(ServiceExtension(service: service, unit: node, content: ''));
      if (order == null) continue;
      for (final misplaced in order.misplaced) {
        final above = misplaced.above.name.lexeme;
        rule.reportAtToken(
          misplaced.member.name,
          arguments: <Object>[
            misplaced.member.name.lexeme,
            above,
            misplaced.isAboveCalled
                ? "since '${service.name.lexeme}' calls it first"
                : "which '${service.name.lexeme}' never calls",
          ],
        );
      }
    }
  }
}
