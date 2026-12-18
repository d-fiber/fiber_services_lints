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
import 'package:fiber_services_lints/src/analysis/services/contract_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_scope.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a contract that gives a `StreamController` or a `Sink`,
/// such as a `StreamSink`: the app could then add to the stream of the
/// service, make it fail or close it, past every check of the service.
///
/// Bad:
///
/// ```dart
/// abstract interface class NotificationService {
///   /// The notifications shown, newest last.
///   StreamController<Notice> get notices;
/// }
/// ```
///
/// Good:
///
/// ```dart
/// abstract interface class NotificationService {
///   /// The notifications shown, newest last.
///   Stream<Notice> get notices;
///
///   /// Shows [notice].
///   void show(Notice notice);
/// }
/// ```
///
/// Every type a member names is read, its parameters and type arguments
/// included.
final class ContractNoStreamController extends AnalysisRule {
  /// The diagnostic: `{0}` is the member, `{1}` the contract, `{2}` the
  /// type.
  static const LintCode code = LintCode(
    'contract_no_stream_controller',
    "'{0}' of '{1}' gives a '{2}': the app could add to the stream of the service, make it fail or close it.",
    correctionMessage:
        "Give a 'Stream' or an 'Observable' the app only reads, and a method of '{1}' for what it may do, such as "
        "'show(notice)'.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The rule, as the plugin registers it.
  ContractNoStreamController()
    : super(
        name: 'contract_no_stream_controller',
        description: 'A contract gives streams to read, never a StreamController or a Sink.',
      );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) =>
      registry.addCompilationUnit(this, _Visitor(this));
}

/// Reports the types that break [ContractNoStreamController].
final class _Visitor extends SimpleAstVisitor<void> {
  final ContractNoStreamController rule;

  _Visitor(this.rule);

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (ServiceSource.of(node) == null) return;
    for (final contract in ContractDeclaration.inUnit(node)) {
      for (final member in contract.members) {
        final names = ContractDeclaration.namesOf(member);
        if (names.isEmpty) continue;
        for (final type in ContractDeclaration.typesOf(member)) {
          if (!ServiceScope.isDartType(type.type, 'Sink')) continue;
          rule.reportAtNode(type, arguments: <Object>[names.first.lexeme, contract.name.lexeme, type.name.lexeme]);
        }
      }
    }
  }
}
