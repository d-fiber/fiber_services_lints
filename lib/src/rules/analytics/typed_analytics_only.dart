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

/// A warning on a use of the `Analytika` facade in `lib/src/` of a services
/// package, such as `Analytika.events.named(...)` or
/// `Analytika.interactions.errorShown(...)`: a service sends only the typed
/// events of its `@Analytics` group, and reads them through `analytika`.
///
/// Bad:
///
/// ```dart
/// Analytika.interactions.errorShown(AppIds.paymentRefused);
/// final paid = Analytika.events.named(const AnalytikaEventName('payment_succeeded')).count;
/// ```
///
/// Good:
///
/// ```dart
/// analytika.errorShown(AppIds.paymentRefused);
/// final paid = analytika.payment.succeeded.count;
/// ```
///
/// The facade reads and sends the analytics of the whole app, screens and
/// taps included, which belong to the app. `lib/init.dart` is not in
/// `lib/src/`, so `Analytika.initialize()` stays there. The quick fix
/// writes `Analytika.interactions.errorShown`, `retried` and `searched` on
/// `analytika`.
final class TypedAnalyticsOnly extends AnalysisRule {
  /// The diagnostic: `{0}` is the use, such as `Analytika.events`.
  static const LintCode code = LintCode(
    'typed_analytics_only',
    "'{0}' reads or writes the analytics of the whole app: a service sends and reads only the typed events of its "
        '@Analytics group.',
    correctionMessage:
        "Declare the event in the group of the file, such as '@Track() void succeeded({required int amountCents});', "
        "run 'dart run fiber_services:build', then use 'analytika.<group>.succeeded'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The name of the facade.
  static const String facade = 'Analytika';

  /// The rule, as the plugin registers it.
  TypedAnalyticsOnly()
    : super(
        name: 'typed_analytics_only',
        description: 'A service sends and reads only the typed events of its @Analytics group.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addSimpleIdentifier(this, _Visitor(this));

  /// Whether [node] names the `Analytika` facade of fiber_services_analytika.
  static bool isFacade(SimpleIdentifier node) {
    final element = node.element;
    return element is ClassElement &&
        element.name == facade &&
        '${element.library.uri}'.startsWith('package:fiber_services_analytika/');
  }
}

/// Reports the uses that break [TypedAnalyticsOnly].
final class _Visitor extends SimpleAstVisitor<void> {
  final TypedAnalyticsOnly rule;

  _Visitor(this.rule);

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (!TypedAnalyticsOnly.isFacade(node)) return;
    final unit = node.root;
    if (unit is! CompilationUnit || !(ServiceSource.of(unit)?.isInSrc ?? false)) return;
    final parent = node.parent;
    final member = switch (parent) {
      PrefixedIdentifier(:final prefix, :final identifier) when prefix == node => identifier.name,
      MethodInvocation(:final target, :final methodName) when target == node => methodName.name,
      PropertyAccess(:final target, :final propertyName) when target == node => propertyName.name,
      _ => null,
    };
    if (member == null || parent == null) return;
    rule.reportAtNode(parent, arguments: <Object>['${TypedAnalyticsOnly.facade}.$member']);
  }
}
