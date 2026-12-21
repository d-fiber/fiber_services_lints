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
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on the events reached in `lib/` of a services package without
/// `events`: through `EventHub`, which holds the listens, or `FakeEvents`,
/// which the build writes for the tests.
///
/// A service sends the typed events of its file and listens to those of
/// any service through `events.<folders>.<event>`, which closes its
/// listens between two tests; a test sends and records them through
/// `FakeEvents`.
///
/// Bad:
///
/// ```dart
/// FakeEvents.payments.paymentSucceeded.send(PaymentSucceeded(orderId: orderId));
/// ```
///
/// Good:
///
/// ```dart
/// events.payments.paymentSucceeded.send(PaymentSucceeded(orderId: orderId));
/// ```
///
/// There is no quick fix: an event of another file is sent by its own
/// service.
final class TypedEventsOnly extends AnalysisRule {
  /// The diagnostic: `{0}` is the name, `{1}` what it is.
  static const LintCode code = LintCode(
    'typed_events_only',
    "'{0}' is {1}: a service sends and listens to the events through 'events'.",
    correctionMessage:
        "Write 'events.<folders>.<event>.send(...)' for an event of this file, or "
        "'events.<folders>.<event>.listen(...)' for any event.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The class of the generated fakes of the events, for the tests.
  static const String fakeEvents = 'FakeEvents';

  /// The class of fiber_services that holds the listens.
  static const String eventHub = 'EventHub';

  /// The rule, as the plugin registers it.
  TypedEventsOnly()
    : super(name: 'typed_events_only', description: "A service reaches the events through 'events' only.");

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));

  /// What [element] is when a service may not name it, or null.
  static String? issueOf(Element? element) {
    if (element is! InterfaceElement) return null;
    final library = '${element.library.uri}';
    if (element.name == fakeEvents && library.endsWith('/gen/fakes.g.dart')) return 'the events of the tests';
    if (element.name == eventHub && ServiceDeclaration.isFromFiberServices(element)) return 'the hub of the events';
    return null;
  }
}

/// Reports the names that break [TypedEventsOnly].
final class _Visitor extends SimpleAstVisitor<void> {
  final TypedEventsOnly rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    node.accept(_Names(rule));
  }
}

/// Finds `EventHub` and `FakeEvents`.
final class _Names extends RecursiveAstVisitor<void> {
  final TypedEventsOnly rule;

  _Names(this.rule);

  @override
  void visitImportDirective(ImportDirective node) {}

  @override
  void visitCommentReference(CommentReference node) {}

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final issue = TypedEventsOnly.issueOf(node.element);
    if (issue != null) rule.reportAtNode(node, arguments: <Object>[node.name, issue]);
  }

  @override
  void visitNamedType(NamedType node) {
    final issue = TypedEventsOnly.issueOf(node.element);
    if (issue != null) rule.reportAtToken(node.name, arguments: <Object>[node.name.lexeme, issue]);
    super.visitNamedType(node);
  }
}
